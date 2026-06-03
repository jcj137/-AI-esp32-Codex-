@echo off
setlocal

cd /d "%~dp0"

echo Demo: command runner with session history
echo.
call run_with_buddy.bat "ping 127.0.0.1 -n 3"
echo.
call buddy_session.bat status
echo.
echo Done.
pause
