@echo off
setlocal

cd /d "%~dp0"

echo Starting ESP32 Desktop Buddy...
echo.
echo A daemon window will open first. Keep it open.
echo Then this window will open the control menu.
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0check_ip_config.ps1"
if errorlevel 1 (
  echo.
  echo IP check failed. Fix the problem above before continuing.
  pause
  exit /b 1
)

start "Buddy Daemon" "%~dp0buddy_daemon.bat"
ping 127.0.0.1 -n 3 >nul

call "%~dp0buddy_menu.bat"
