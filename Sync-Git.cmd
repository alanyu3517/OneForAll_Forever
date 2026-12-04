@echo off
cd /d "%~dp0"
pwsh -NoProfile -File "%~dp0tools\Sync-Git.ps1"
if errorlevel 1 echo Git sync stopped. Read the error above.
pause
