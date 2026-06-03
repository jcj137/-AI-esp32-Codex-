@echo off
setlocal

cd /d "%~dp0"
echo Demo workflow events
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_workflow_event.ps1" thinking "event stream start"
timeout /t 2 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_workflow_event.ps1" touch "event stream heartbeat"
timeout /t 2 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_workflow_event.ps1" speaking "event stream output"
timeout /t 2 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_workflow_event.ps1" success "event stream done"
timeout /t 1 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_workflow_event.ps1" idle "event stream reset"
echo.
echo Done.
