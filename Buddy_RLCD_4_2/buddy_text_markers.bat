@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0buddy_text_markers.ps1" -Mode watch
