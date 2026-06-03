@echo off
setlocal
cd /d "%~dp0"

call desktop_ai_adapter_template.bat --provider claude --preview-command "Say one short sentence for an ESP32 desktop buddy test."
