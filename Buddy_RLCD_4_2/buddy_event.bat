@echo off
setlocal

cd /d "%~dp0"

if "%~1"=="" (
  echo Usage:
  echo   buddy_event.bat start
  echo   buddy_event.bat speaking
  echo   buddy_event.bat success
  echo   buddy_event.bat error
  echo   buddy_event.bat idle
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0buddy_event.ps1" %*
