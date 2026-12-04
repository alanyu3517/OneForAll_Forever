@echo off
cd /d "%~dp0"
pwsh -NoProfile -File "%~dp0tools\Setup-CurseForge.ps1"
if errorlevel 1 echo Token setup failed. Read the error above.
pause
