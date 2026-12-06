@echo off
setlocal
set "NAV_PWSH=%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe"
if not exist "%NAV_PWSH%" set "NAV_PWSH=%ProgramFiles%\PowerShell\7\pwsh.exe"
if not exist "%NAV_PWSH%" (
  echo PowerShell 7 is required. Install Microsoft.PowerShell first.
  pause
  exit /b 1
)
"%NAV_PWSH%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-NavQueue.ps1"
set "NAV_RESULT=%ERRORLEVEL%"
echo.
pause
exit /b %NAV_RESULT%
