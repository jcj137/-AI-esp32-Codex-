@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0buddy_state_guard.ps1" -Mode watch
