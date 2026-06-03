@echo off
setlocal

if "%~1"=="" (
  echo Usage:
  echo   send_http_state.bat happy
  echo   send_http_state.bat thinking
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8765/state/%~1' | Select-Object -ExpandProperty Content"
