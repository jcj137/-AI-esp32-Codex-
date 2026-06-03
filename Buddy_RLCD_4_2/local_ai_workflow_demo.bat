@echo off
setlocal
cd /d "%~dp0"

set "SCRIPT=%~dp0local_ai_workflow_demo.py"
set "CODEX_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"

if "%~1"=="" (
  set "TASK=Explain the current desktop buddy status"
) else (
  set "TASK=%*"
)

python -c "import sys; sys.exit(0)" >nul 2>nul
if not errorlevel 1 (
  python "%SCRIPT%" %*
  goto done
)

py -c "import sys; sys.exit(0)" >nul 2>nul
if not errorlevel 1 (
  py "%SCRIPT%" %*
  goto done
)

if exist "%CODEX_PY%" (
  "%CODEX_PY%" "%SCRIPT%" %*
  goto done
)

echo Cannot find Python.
echo Use buddy_cli.bat mark-demo or install Python.
exit /b 1

:done
