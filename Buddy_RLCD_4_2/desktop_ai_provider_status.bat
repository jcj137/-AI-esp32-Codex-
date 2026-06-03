@echo off
setlocal
cd /d "%~dp0"

call desktop_ai_adapter_template.bat --list-providers
