@echo off
setlocal

set MOSQUITTO=C:\Program Files\mosquitto\mosquitto.exe
set CONF=%~dp0mosquitto_buddy.conf

echo Starting Buddy MQTT broker...
echo Config: %CONF%
echo.
echo Keep this window open while using the ESP32 buddy.
echo Press Ctrl+C to stop MQTT.
echo.

"%MOSQUITTO%" -c "%CONF%" -v
