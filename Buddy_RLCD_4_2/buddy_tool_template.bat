@echo off
setlocal
cd /d "%~dp0"

call append_text_marker.bat start "bat template started"
timeout /t 1 /nobreak >nul

call append_text_marker.bat touch "bat template running"
timeout /t 1 /nobreak >nul

call append_text_marker.bat speaking "bat template output"
echo Do your real bat work here.
timeout /t 1 /nobreak >nul

call append_text_marker.bat success "bat template finished"
pause
