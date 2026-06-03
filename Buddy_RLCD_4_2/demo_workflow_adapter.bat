@echo off
setlocal

cd /d "%~dp0"
echo Demo workflow adapter
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_workflow_state.ps1" thinking "demo workflow start"
timeout /t 2 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_workflow_state.ps1" touch "demo heartbeat"
timeout /t 2 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_workflow_state.ps1" speaking "demo output"
timeout /t 2 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_workflow_state.ps1" success "demo done"
timeout /t 1 > nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_workflow_state.ps1" idle "demo reset"
echo.
echo Done.
