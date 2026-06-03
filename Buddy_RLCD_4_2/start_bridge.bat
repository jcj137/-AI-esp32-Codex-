@echo off
setlocal

cd /d "%~dp0"

echo Starting Buddy file-to-MQTT bridge...
echo Keep this window open.
echo Edit buddy_state.txt or run set_buddy_state.ps1 to change the ESP32 state.
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0buddy_bridge.ps1"
