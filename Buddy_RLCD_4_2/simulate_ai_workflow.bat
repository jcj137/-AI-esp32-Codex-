@echo off
setlocal

cd /d "%~dp0"

echo Simulating an AI workflow...
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" thinking
echo AI is thinking...
ping 127.0.0.1 -n 4 >nul

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" speaking
echo AI is speaking...
ping 127.0.0.1 -n 4 >nul

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" happy
echo AI finished successfully.
ping 127.0.0.1 -n 3 >nul

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" idle
echo Back to idle.
echo.
echo Done.
