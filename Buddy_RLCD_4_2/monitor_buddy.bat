@echo off
setlocal

set MQTT_SUB=C:\Program Files\mosquitto\mosquitto_sub.exe
set MQTT_HOST=127.0.0.1
set MQTT_PORT=1884

echo Monitoring buddy MQTT topics...
echo Topic filter: buddy/#
echo Press Ctrl+C to stop.
echo.

"%MQTT_SUB%" -h %MQTT_HOST% -p %MQTT_PORT% -v -t buddy/#
