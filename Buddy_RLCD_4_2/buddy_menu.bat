@echo off
setlocal

cd /d "%~dp0"

:menu
cls
echo ==========================================
echo  ESP32 Desktop Buddy - Beginner Menu
echo ==========================================
echo.
echo  Basic:
echo   1. Ensure / start desktop services
echo   2. Health check
echo   3. Full diagnostic report
echo   4. Open web control panel
echo.
echo  Send state:
echo   5. idle
echo   6. thinking
echo   7. happy
echo   8. sad
echo   9. speaking
echo  10. error
echo.
echo  Demos:
echo  11. Demo all states
echo  12. Demo text markers
echo  13. Demo Python tool template
echo  14. Demo PowerShell tool template
echo  15. Demo bat tool template
echo  16. Demo local AI workflow
echo  17. Demo local AI error path
echo  18. Demo desktop AI adapter template
echo  19. Check AI provider commands
echo  20. Preview Claude command
echo  21. Preview Codex command
echo  22. Real Claude smoke test
echo  23. Real Codex smoke test
echo  24. Show last desktop AI result
echo.
echo  Maintenance:
echo  25. Check computer IP vs Arduino MQTT_HOST
echo  26. Update Arduino MQTT_HOST to current IP
echo  27. Firmware upload preflight
echo  28. Snapshot MQTT messages
echo  29. Check project files and IP
echo  30. Full self-test
echo  31. Cleanup logs and old reports
echo  32. Stop desktop services
echo.
echo   0. Exit
echo.
set /p CHOICE=Choose a number and press Enter: 

if "%CHOICE%"=="1" call buddy_cli.bat ensure & goto wait
if "%CHOICE%"=="2" call buddy_cli.bat health & goto wait
if "%CHOICE%"=="3" call buddy_cli.bat report-full & goto wait
if "%CHOICE%"=="4" call start_web_buddy.bat & goto wait
if "%CHOICE%"=="5" call send_state.bat idle & goto wait
if "%CHOICE%"=="6" call send_state.bat thinking & goto wait
if "%CHOICE%"=="7" call send_state.bat happy & goto wait
if "%CHOICE%"=="8" call send_state.bat sad & goto wait
if "%CHOICE%"=="9" call send_state.bat speaking & goto wait
if "%CHOICE%"=="10" call send_state.bat error & goto wait
if "%CHOICE%"=="11" call demo_states.bat & goto wait
if "%CHOICE%"=="12" call buddy_cli.bat mark-demo & goto wait
if "%CHOICE%"=="13" call buddy_cli.bat py-demo & goto wait
if "%CHOICE%"=="14" call buddy_cli.bat ps-template & goto wait
if "%CHOICE%"=="15" call buddy_cli.bat bat-template & goto wait
if "%CHOICE%"=="16" call buddy_cli.bat ai-demo & goto wait
if "%CHOICE%"=="17" call buddy_cli.bat ai-demo-fail & goto wait
if "%CHOICE%"=="18" call buddy_cli.bat ai-template & goto wait
if "%CHOICE%"=="19" call buddy_cli.bat ai-providers & goto wait
if "%CHOICE%"=="20" call buddy_cli.bat ai-claude-preview & goto wait
if "%CHOICE%"=="21" call buddy_cli.bat ai-codex-preview & goto wait
if "%CHOICE%"=="22" call buddy_cli.bat ai-claude-smoke & goto wait
if "%CHOICE%"=="23" call buddy_cli.bat ai-codex-smoke & goto wait
if "%CHOICE%"=="24" call buddy_cli.bat ai-last & goto wait
if "%CHOICE%"=="25" call buddy_cli.bat ipcheck & goto wait
if "%CHOICE%"=="26" call buddy_cli.bat ipfix & goto wait
if "%CHOICE%"=="27" call buddy_cli.bat upload-preflight & goto wait
if "%CHOICE%"=="28" call buddy_cli.bat snapshot & goto wait
if "%CHOICE%"=="29" call buddy_cli.bat check & goto wait
if "%CHOICE%"=="30" call buddy_cli.bat self-test & goto wait
if "%CHOICE%"=="31" call buddy_cli.bat cleanup & goto wait
if "%CHOICE%"=="32" call buddy_cli.bat stop & goto wait
if "%CHOICE%"=="0" exit /b 0

echo.
echo Invalid choice: %CHOICE%

:wait
echo.
pause
goto menu
