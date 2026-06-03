@echo off
setlocal
cd /d "%~dp0"
call "%~dp0local_ai_workflow_demo.bat" --fail "simulated failure test"
