@echo off
setlocal
cd /d "%~dp0"
echo Demo: text markers -> workflow events -> buddy state
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_text_marker.ps1" start "text marker demo started"
timeout /t 2 /nobreak >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_text_marker.ps1" touch "text marker demo heartbeat"
timeout /t 2 /nobreak >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_text_marker.ps1" speaking "text marker demo output"
timeout /t 2 /nobreak >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_text_marker.ps1" success "text marker demo finished"
echo.
echo If buddy_text_markers.bat, buddy_workflow_events.bat, and buddy_workflow_adapter.bat are running, the screen should move through thinking/speaking/happy.
pause
