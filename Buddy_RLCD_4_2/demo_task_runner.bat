@echo off
setlocal

cd /d "%~dp0"
if not exist "%~dp0buddy_tasks" mkdir "%~dp0buddy_tasks"

> "%~dp0buddy_tasks\demo_echo.json" echo {"command":"echo task runner ok","note":"demo task runner"}
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0buddy_task_runner.ps1" -Mode once
pause
