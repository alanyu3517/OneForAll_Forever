@echo off
cd /d "%~dp0"
pwsh -NoProfile -File "%~dp0tools\Release.ps1" -Interactive
if errorlevel 1 echo Release preparation failed. Read the error above.
pause
