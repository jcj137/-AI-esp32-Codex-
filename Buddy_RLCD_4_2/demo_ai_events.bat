@echo off
setlocal

cd /d "%~dp0"

echo Demo: generic AI event flow
echo.

call buddy_event.bat start "task started"
ping 127.0.0.1 -n 4 >nul

call buddy_event.bat speaking "answer streaming"
ping 127.0.0.1 -n 4 >nul

call buddy_event.bat success "task finished"
ping 127.0.0.1 -n 3 >nul

call buddy_event.bat idle "ready"
echo.
echo Done.
