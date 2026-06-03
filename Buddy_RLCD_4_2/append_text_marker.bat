@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0append_text_marker.ps1" %*
