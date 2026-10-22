@echo off
rem Builds the Windows exe on this machine, with no checks or tests: see tools\build_windows.ps1 and docs\RELEASE.md.
rem Runs the script with the execution policy bypassed for this one run, so Windows' default "scripts are disabled" does not stop it.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_windows.ps1" %*
set RESULT=%ERRORLEVEL%
rem Started by a double click: keep the window open so the result can be read.
echo %cmdcmdline% | find /i "%~nx0" >nul && pause
exit /b %RESULT%
