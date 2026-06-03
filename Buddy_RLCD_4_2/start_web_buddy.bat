@echo off
setlocal

cd /d "%~dp0"

echo Starting ESP32 Desktop Buddy web mode...
echo.
echo This opens:
echo   1. Buddy Daemon window
echo   2. Buddy HTTP Server window
echo   3. Browser control panel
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

start "Buddy HTTP Server" "%~dp0buddy_http_server.bat"
ping 127.0.0.1 -n 3 >nul

call "%~dp0open_control_panel.bat"
