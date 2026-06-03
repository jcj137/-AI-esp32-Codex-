#include <Arduino.h>
#include <WiFi.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>

#include "display_bsp.h"
#include "adc_bsp.h"
#include "src/app_bsp/lvgl_bsp.h"
#include "ui_buddy.h"

// ===== User configuration =====
// Open this file in Arduino IDE and edit only this block first.
static const char *WIFI_SSID = "JCST3L";
static const char *WIFI_PASSWORD = "jinchanst3l";

static const char *MQTT_HOST = "192.168.137.50";
static const uint16_t MQTT_PORT = 1884;
static const char *MQTT_USER = "";
static const char *MQTT_PASSWORD = "";

static const char *MQTT_TOPIC_STATE = "buddy/state";
static const char *MQTT_TOPIC_CURRENT_STATE = "buddy/current_state";
static const char *MQTT_TOPIC_AVAILABILITY = "buddy/availability";
static const char *MQTT_TOPIC_IP = "buddy/ip";
static const char *MQTT_TOPIC_UPTIME = "buddy/uptime";
static const char *MQTT_TOPIC_WIFI_RSSI = "buddy/wifi_rssi";
static const char *DEVICE_ID = "esp32-s3-rlcd-buddy";

static constexpr int kDisplayWidth = 400;
static constexpr int kDisplayHeight = 300;
static constexpr int kKeyPin = 18;

DisplayPort RlcdPort(12, 11, 5, 40, 41, kDisplayWidth, kDisplayHeight);
WiFiClient wifi_client;
PubSubClient mqtt_client(wifi_client);

static uint32_t last_status_ms = 0;
static uint32_t last_heartbeat_ms = 0;
static uint32_t last_key_ms = 0;
static uint32_t last_wifi_retry_ms = 0;
static uint32_t last_mqtt_retry_ms = 0;
static bool last_key_pressed = false;
static bool last_wifi_connected = false;
static bool last_mqtt_connected = false;
static String last_ip_address = "--";

static void PublishHeartbeat() {
  if (!mqtt_client.connected()) {
    return;
  }

  char text[16];

  snprintf(text, sizeof(text), "%lu", (unsigned long)(millis() / 1000));
  mqtt_client.publish(MQTT_TOPIC_UPTIME, text, true);

  snprintf(text, sizeof(text), "%ld", (long)WiFi.RSSI());
  mqtt_client.publish(MQTT_TOPIC_WIFI_RSSI, text, true);
}

static void PublishDeviceStatus() {
  if (!mqtt_client.connected()) {
    return;
  }

  const char *current_state = Buddy_CurrentExpression();
  const String ip_address = (WiFi.status() == WL_CONNECTED) ? WiFi.localIP().toString() : "--";

  mqtt_client.publish(MQTT_TOPIC_AVAILABILITY, "online", true);
  mqtt_client.publish(MQTT_TOPIC_CURRENT_STATE, current_state, true);
  mqtt_client.publish(MQTT_TOPIC_IP, ip_address.c_str(), true);
  PublishHeartbeat();
}

static void Lvgl_FlushCallback(lv_display_t *drv, const lv_area_t *area, uint8_t *color_map) {
  uint16_t *buffer = (uint16_t *)color_map;

  for (int y = area->y1; y <= area->y2; y++) {
    for (int x = area->x1; x <= area->x2; x++) {
      uint8_t color = (*buffer < 0x7fff) ? ColorBlack : ColorWhite;
      RlcdPort.RLCD_SetPixel(x, y, color);
      buffer++;
    }
  }

  RlcdPort.RLCD_Display();
  lv_display_flush_ready(drv);
}

static void ApplyState(const char *state) {
  bool accepted = false;

  if (Lvgl_lock(100)) {
    accepted = Buddy_SetExpression(state);
    Lvgl_unlock();
  }

  if (!accepted) {
    Serial.printf("Unknown state: %s\n", state ? state : "(null)");
    if (Lvgl_lock(100)) {
      Buddy_SetExpression("error");
      Lvgl_unlock();
    }
    return;
  }

  Serial.printf("State changed: %s\n", state);
  PublishDeviceStatus();
}

static String ExtractStateFromPayload(byte *payload, unsigned int length) {
  String text;
  text.reserve(length + 1);
  for (unsigned int i = 0; i < length; i++) {
    text += (char)payload[i];
  }
  text.trim();

  if (text.length() == 0) {
    return "";
  }

  if (text[0] == '{') {
    StaticJsonDocument<192> doc;
    DeserializationError err = deserializeJson(doc, text);
    if (err) {
      Serial.printf("JSON parse failed: %s\n", err.c_str());
      return "";
    }

    const char *json_state = doc["state"] | "";
    if (json_state[0] == '\0') {
      json_state = doc["expr"] | "";
    }

    String parsed = json_state;
    parsed.trim();
    parsed.toLowerCase();
    return parsed;
  }

  if (text.length() >= 2 && text[0] == '"' && text[text.length() - 1] == '"') {
    text = text.substring(1, text.length() - 1);
    text.trim();
  }

  text.toLowerCase();
  return text;
}

static void MqttCallback(char *topic, byte *payload, unsigned int length) {
  if (strcmp(topic, MQTT_TOPIC_STATE) != 0) {
    return;
  }

  String payload_text;
  payload_text.reserve(length + 1);
  for (unsigned int i = 0; i < length; i++) {
    payload_text += (char)payload[i];
  }
  Serial.printf("MQTT received [%s]: %s\n", topic, payload_text.c_str());

  String state = ExtractStateFromPayload(payload, length);
  ApplyState(state.c_str());
}

static void StartWifi() {
  WiFi.mode(WIFI_STA);
  WiFi.setSleep(false);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.printf("Connecting WiFi SSID=%s\n", WIFI_SSID);
}

static void MaintainWifi() {
  if (WiFi.status() == WL_CONNECTED) {
    return;
  }

  const uint32_t now = millis();
  if (now - last_wifi_retry_ms >= 10000) {
    last_wifi_retry_ms = now;
    Serial.println("Retrying WiFi...");
    WiFi.disconnect();
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  }
}

static void MaintainMqtt() {
  if (WiFi.status() != WL_CONNECTED) {
    return;
  }

  if (mqtt_client.connected()) {
    mqtt_client.loop();
    return;
  }

  const uint32_t now = millis();
  if (now - last_mqtt_retry_ms < 5000) {
    return;
  }
  last_mqtt_retry_ms = now;

  Serial.printf("Connecting MQTT %s:%u...\n", MQTT_HOST, MQTT_PORT);

  bool connected = false;
  if (MQTT_USER[0] != '\0') {
    connected = mqtt_client.connect(
      DEVICE_ID,
      MQTT_USER,
      MQTT_PASSWORD,
      MQTT_TOPIC_AVAILABILITY,
      0,
      true,
      "offline"
    );
  } else {
    connected = mqtt_client.connect(
      DEVICE_ID,
      MQTT_TOPIC_AVAILABILITY,
      0,
      true,
      "offline"
    );
  }

  if (connected) {
    mqtt_client.subscribe(MQTT_TOPIC_STATE);
    Serial.printf("MQTT connected. Subscribed: %s\n", MQTT_TOPIC_STATE);
    PublishDeviceStatus();
  } else {
    Serial.printf("MQTT connect failed, rc=%d\n", mqtt_client.state());
  }
}

static void UpdateConnectionStatus() {
  const bool wifi_connected = (WiFi.status() == WL_CONNECTED);
  const bool mqtt_connected = mqtt_client.connected();
  String ip_address = wifi_connected ? WiFi.localIP().toString() : "--";

  if (wifi_connected != last_wifi_connected) {
    last_wifi_connected = wifi_connected;
    if (wifi_connected) {
      Serial.printf("WiFi connected. IP=%s\n", ip_address.c_str());
    } else {
      Serial.println("WiFi disconnected");
    }
  }

  if (mqtt_connected != last_mqtt_connected) {
    last_mqtt_connected = mqtt_connected;
    Serial.printf("MQTT status: %s\n", mqtt_connected ? "connected" : "disconnected");
  }

  if (ip_address != last_ip_address) {
    last_ip_address = ip_address;
  }

  if (Lvgl_lock(50)) {
    Buddy_SetConnectionStatus(wifi_connected, mqtt_connected, ip_address.c_str());
    Lvgl_unlock();
  }
}

static void PollKeyButton() {
  const bool key_pressed = (digitalRead(kKeyPin) == LOW);
  const uint32_t now = millis();

  if (key_pressed && !last_key_pressed && (now - last_key_ms > 250)) {
    last_key_ms = now;
  if (Lvgl_lock(50)) {
    Buddy_NextMood();
    PublishDeviceStatus();
    Lvgl_unlock();
  }
  }

  last_key_pressed = key_pressed;
}

void setup() {
  Serial.begin(115200);
  delay(300);
  Serial.println("Buddy_RLCD_4_2 starting");

  pinMode(kKeyPin, INPUT_PULLUP);

  Adc_PortInit();
  RlcdPort.RLCD_Init();
  Lvgl_PortInit(kDisplayWidth, kDisplayHeight, Lvgl_FlushCallback);

  if (Lvgl_lock(-1)) {
    Buddy_Create();
    Buddy_SetConnectionStatus(false, false, "--");
    Lvgl_unlock();
  }

  StartWifi();
  mqtt_client.setServer(MQTT_HOST, MQTT_PORT);
  mqtt_client.setCallback(MqttCallback);
  mqtt_client.setBufferSize(256);

  Serial.println("Supported states: idle, thinking, happy, sad, speaking, error");
  Serial.printf("MQTT topic: %s\n", MQTT_TOPIC_STATE);
  Serial.printf("MQTT status topics: %s, %s, %s\n",
                MQTT_TOPIC_AVAILABILITY,
                MQTT_TOPIC_CURRENT_STATE,
                MQTT_TOPIC_IP);
  Serial.printf("MQTT heartbeat topics: %s, %s\n",
                MQTT_TOPIC_UPTIME,
                MQTT_TOPIC_WIFI_RSSI);
}

void loop() {
  MaintainWifi();
  MaintainMqtt();
  PollKeyButton();

  const uint32_t now = millis();
  if (now - last_status_ms >= 1000) {
    last_status_ms = now;
    UpdateConnectionStatus();
  }

  if (now - last_heartbeat_ms >= 30000) {
    last_heartbeat_ms = now;
    PublishHeartbeat();
  }

  vTaskDelay(pdMS_TO_TICKS(20));
}


