@echo off
setlocal

cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0stop_buddy.ps1"
ping 127.0.0.1 -n 3 >nul
call "%~dp0start_buddy.bat"
