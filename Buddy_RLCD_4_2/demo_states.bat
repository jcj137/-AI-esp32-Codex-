@echo off
setlocal

cd /d "%~dp0"

call send_state.bat idle
ping 127.0.0.1 -n 3 >nul
call send_state.bat thinking
ping 127.0.0.1 -n 3 >nul
call send_state.bat happy
ping 127.0.0.1 -n 3 >nul
call send_state.bat speaking
ping 127.0.0.1 -n 3 >nul
call send_state.bat sad
ping 127.0.0.1 -n 3 >nul
call send_state.bat error
ping 127.0.0.1 -n 3 >nul
call send_state.bat idle

echo Demo finished.
