@echo off
setlocal
cd /d "%~dp0"

set "SCRIPT=%~dp0desktop_ai_adapter_template.py"
set "CODEX_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"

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
exit /b 1

:done
