@echo off
setlocal

cd /d "%~dp0"

echo This demo runs a fake computer task with buddy states.
echo The buddy should show thinking, then happy, then idle.
echo.

call run_with_buddy.bat "ping 127.0.0.1 -n 4"

echo.
echo Demo command task finished.
pause
