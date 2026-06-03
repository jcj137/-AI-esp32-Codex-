@echo off
setlocal

cd /d "%~dp0"

echo Demo: task session recording
echo.

call buddy_session.bat start "demo task"
ping 127.0.0.1 -n 3 >nul

call buddy_session.bat speaking "demo output"
ping 127.0.0.1 -n 3 >nul

call buddy_session.bat success "demo done"
ping 127.0.0.1 -n 2 >nul

call buddy_session.bat status
echo.
echo Done.
