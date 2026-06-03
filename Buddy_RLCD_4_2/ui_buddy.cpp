#include "ui_buddy.h"

#include <stdio.h>
#include <string.h>

namespace {

enum BuddyMood : uint8_t {
  MoodIdle = 0,
  MoodThinking,
  MoodHappy,
  MoodSad,
  MoodSpeaking,
  MoodError,
  MoodCount
};

struct MoodView {
  const char *name;
  const char *face;
  const char *face_alt;
  const char *zh;
  bool animated;
};

const MoodView kMoods[MoodCount] = {
  {
    "idle",
    "  .----.\n"
    " / o  o \\\n"
    "|   ^   |\n"
    " \\_--_/",
    "  .----.\n"
    " / -  - \\\n"
    "|   ^   |\n"
    " \\_--_/",
    "Dai ji zhong",
    true
  },
  {
    "thinking",
    "  .----.\n"
    " / -  o \\\n"
    "|  ...  |\n"
    " \\_??_/",
    "  .----.\n"
    " / o  - \\\n"
    "|  ???  |\n"
    " \\_.._/",
    "Si kao zhong",
    true
  },
  {
    "happy",
    "  .----.\n"
    " / ^  ^ \\\n"
    "|  \\__/ |\n"
    " \\____/",
    "  .----.\n"
    " / ^  ^ \\\n"
    "|  \\__/ |\n"
    " \\____/",
    "Kai xin",
    false
  },
  {
    "sad",
    "  .----.\n"
    " / .  . \\\n"
    "|   --  |\n"
    " \\_~~_/",
    "  .----.\n"
    " / .  . \\\n"
    "|   --  |\n"
    " \\_~~_/",
    "Nan guo",
    false
  },
  {
    "speaking",
    "  .----.\n"
    " / o  o \\\n"
    "|  ___  |\n"
    " \\_OO_/",
    "  .----.\n"
    " / o  o \\\n"
    "|   O   |\n"
    " \\_--_/",
    "Shuo hua zhong",
    true
  },
  {
    "error",
    "  .----.\n"
    " / !  ! \\\n"
    "|  !!!  |\n"
    " \\_XX_/",
    "  .----.\n"
    " / !  ! \\\n"
    "|  !!!  |\n"
    " \\_XX_/",
    "Chu cuo le",
    false
  }
};

lv_obj_t *screen = nullptr;
lv_obj_t *wifi_label = nullptr;
lv_obj_t *mqtt_label = nullptr;
lv_obj_t *ip_label = nullptr;
lv_obj_t *face_label = nullptr;
lv_obj_t *state_label = nullptr;
lv_obj_t *zh_label = nullptr;
BuddyMood current_mood = MoodIdle;
bool animation_frame = false;

void SetMonoStyle(lv_obj_t *obj) {
  lv_obj_set_style_bg_color(obj, lv_color_white(), 0);
  lv_obj_set_style_text_color(obj, lv_color_black(), 0);
  lv_obj_set_style_border_color(obj, lv_color_black(), 0);
}

void ApplyMood() {
  const MoodView &mood = kMoods[current_mood];
  lv_label_set_text(face_label, animation_frame ? mood.face_alt : mood.face);
  lv_label_set_text(state_label, kMoods[current_mood].name);
  lv_label_set_text(zh_label, kMoods[current_mood].zh);
}

bool FindMood(const char *expr, BuddyMood *mood) {
  if (expr == nullptr || mood == nullptr) {
    return false;
  }

  for (uint8_t i = 0; i < MoodCount; i++) {
    if (strcmp(expr, kMoods[i].name) == 0) {
      *mood = static_cast<BuddyMood>(i);
      return true;
    }
  }

  return false;
}

void ScreenEvent(lv_event_t *event) {
  if (lv_event_get_code(event) == LV_EVENT_CLICKED) {
    Buddy_NextMood();
  }
}

void AnimationTimer(lv_timer_t *timer) {
  (void)timer;

  if (!kMoods[current_mood].animated) {
    return;
  }

  animation_frame = !animation_frame;
  ApplyMood();
}

}  // namespace

void Buddy_Create() {
  screen = lv_obj_create(nullptr);
  lv_obj_remove_style_all(screen);
  lv_obj_set_size(screen, LV_PCT(100), LV_PCT(100));
  lv_obj_set_style_bg_opa(screen, LV_OPA_COVER, 0);
  SetMonoStyle(screen);
  lv_obj_add_flag(screen, LV_OBJ_FLAG_CLICKABLE);
  lv_obj_add_event_cb(screen, ScreenEvent, LV_EVENT_CLICKED, nullptr);

  wifi_label = lv_label_create(screen);
  SetMonoStyle(wifi_label);
  lv_label_set_text(wifi_label, "WiFi: --");
  lv_obj_align(wifi_label, LV_ALIGN_TOP_LEFT, 10, 8);

  mqtt_label = lv_label_create(screen);
  SetMonoStyle(mqtt_label);
  lv_label_set_text(mqtt_label, "MQTT: --");
  lv_obj_align(mqtt_label, LV_ALIGN_TOP_RIGHT, -10, 8);

  ip_label = lv_label_create(screen);
  SetMonoStyle(ip_label);
  lv_label_set_text(ip_label, "IP: --");
  lv_obj_align(ip_label, LV_ALIGN_TOP_MID, 0, 34);

  lv_obj_t *top_line = lv_line_create(screen);
  static lv_point_precise_t top_points[] = {{0, 62}, {400, 62}};
  lv_line_set_points(top_line, top_points, 2);
  lv_obj_set_style_line_color(top_line, lv_color_black(), 0);
  lv_obj_set_style_line_width(top_line, 2, 0);

  face_label = lv_label_create(screen);
  SetMonoStyle(face_label);
  lv_obj_set_style_text_align(face_label, LV_TEXT_ALIGN_CENTER, 0);
  lv_obj_set_width(face_label, 360);
  lv_label_set_long_mode(face_label, LV_LABEL_LONG_WRAP);
  lv_obj_align(face_label, LV_ALIGN_CENTER, 0, -54);

  state_label = lv_label_create(screen);
  SetMonoStyle(state_label);
  lv_obj_set_style_text_align(state_label, LV_TEXT_ALIGN_CENTER, 0);
  lv_obj_align(state_label, LV_ALIGN_CENTER, 0, 48);

  zh_label = lv_label_create(screen);
  SetMonoStyle(zh_label);
  lv_obj_set_style_text_align(zh_label, LV_TEXT_ALIGN_CENTER, 0);
  lv_obj_set_width(zh_label, 380);
  lv_label_set_long_mode(zh_label, LV_LABEL_LONG_DOT);
  lv_obj_align(zh_label, LV_ALIGN_CENTER, 0, 82);

  ApplyMood();
  lv_timer_create(AnimationTimer, 650, nullptr);
  lv_screen_load(screen);
}

void Buddy_SetConnectionStatus(bool wifi_connected, bool mqtt_connected, const char *ip_address) {
  char text[32];

  lv_label_set_text(wifi_label, wifi_connected ? "WiFi: OK" : "WiFi: --");
  lv_label_set_text(mqtt_label, mqtt_connected ? "MQTT: OK" : "MQTT: --");

  snprintf(text, sizeof(text), "IP: %s", (ip_address != nullptr && ip_address[0] != '\0') ? ip_address : "--");
  lv_label_set_text(ip_label, text);
}

void Buddy_NextMood() {
  current_mood = static_cast<BuddyMood>((current_mood + 1) % MoodCount);
  animation_frame = false;
  ApplyMood();
}

bool Buddy_SetExpression(const char *expr) {
  BuddyMood mood;
  if (!FindMood(expr, &mood)) {
    return false;
  }

  current_mood = mood;
  animation_frame = false;
  ApplyMood();
  return true;
}

const char *Buddy_CurrentExpression() {
  return kMoods[current_mood].name;
}
