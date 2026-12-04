@echo off
cd /d "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File "%~dp0tools\Setup-CurseForge.ps1"
if errorlevel 1 echo Token setup failed. Read the error above.
pause
