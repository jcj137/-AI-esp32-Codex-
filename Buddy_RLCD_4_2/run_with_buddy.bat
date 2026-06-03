@echo off
setlocal

cd /d "%~dp0"

if "%~1"=="" (
  echo Usage:
  echo   run_with_buddy.bat "ping 127.0.0.1 -n 3"
  echo   run_with_buddy.bat "dir"
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_with_buddy.ps1" "%~1"
exit /b %ERRORLEVEL%
