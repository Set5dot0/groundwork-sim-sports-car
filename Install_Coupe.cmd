@echo off
setlocal
set "CoupePowerShell=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if defined PROCESSOR_ARCHITEW6432 set "CoupePowerShell=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%CoupePowerShell%" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Manage_Coupe.ps1" -Action Install
set "CoupeResult=%ERRORLEVEL%"
pause
exit /b %CoupeResult%
