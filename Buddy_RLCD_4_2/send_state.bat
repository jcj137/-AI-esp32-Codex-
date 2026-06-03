@echo off
setlocal

set MQTT_PUB=C:\Program Files\mosquitto\mosquitto_pub.exe
set MQTT_HOST=127.0.0.1
set MQTT_PORT=1884
set MQTT_TOPIC=buddy/state

if "%~1"=="" (
  echo Usage:
  echo   send_state.bat idle
  echo   send_state.bat thinking
  echo   send_state.bat happy
  echo   send_state.bat sad
  echo   send_state.bat speaking
  echo   send_state.bat error
  exit /b 1
)

set STATE=%~1

if /I not "%STATE%"=="idle" if /I not "%STATE%"=="thinking" if /I not "%STATE%"=="happy" if /I not "%STATE%"=="sad" if /I not "%STATE%"=="speaking" if /I not "%STATE%"=="error" (
  echo Invalid state: %STATE%
  echo Valid states: idle, thinking, happy, sad, speaking, error
  exit /b 1
)

"%MQTT_PUB%" -h %MQTT_HOST% -p %MQTT_PORT% -t %MQTT_TOPIC% -m %STATE%
if errorlevel 1 (
  echo Failed to send state: %STATE%
  exit /b 1
)

echo Sent state: %STATE%
