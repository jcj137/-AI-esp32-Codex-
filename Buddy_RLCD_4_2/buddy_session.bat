@echo off
setlocal

cd /d "%~dp0"

if "%~1"=="" (
  echo Usage:
  echo   buddy_session.bat start "task note"
  echo   buddy_session.bat speaking
  echo   buddy_session.bat touch "heartbeat"
  echo   buddy_session.bat success
  echo   buddy_session.bat error
  echo   buddy_session.bat status
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0buddy_session.ps1" %*
