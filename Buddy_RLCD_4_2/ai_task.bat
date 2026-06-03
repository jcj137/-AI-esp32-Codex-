@echo off
setlocal

cd /d "%~dp0"

echo ============================
echo  Simulated AI Task
echo ============================
echo.
set /p TASK=Describe the task, then press Enter: 
echo.
echo Task: %TASK%
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" thinking
echo Buddy state: thinking
echo.
pause

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" speaking
echo Buddy state: speaking
echo.
echo Pretend the AI is answering now.
echo Press Enter when the answer is done.
pause

echo.
echo Result:
echo   1. success
echo   2. error
echo.
set /p RESULT=Choose 1 or 2, then press Enter: 

if "%RESULT%"=="2" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" error
  echo Buddy state: error
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" happy
  echo Buddy state: happy
)

ping 127.0.0.1 -n 4 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set_buddy_state.ps1" idle
echo Buddy state: idle
echo.
echo Done.
pause
