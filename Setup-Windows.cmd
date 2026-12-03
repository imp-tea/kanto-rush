@echo off
setlocal
pushd "%~dp0" || exit /b 1
set "PYTHONUTF8=1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "installer\windows.ps1" %*
set "result=%errorlevel%"
popd
if not "%result%"=="0" if not defined CI pause
exit /b %result%
