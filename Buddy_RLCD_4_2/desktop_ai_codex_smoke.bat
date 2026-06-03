@echo off
setlocal
cd /d "%~dp0"

call desktop_ai_adapter_template.bat --provider codex --timeout-seconds 60 "Reply with exactly this text: buddy-ok"
