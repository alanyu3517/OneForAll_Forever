@echo off
cd /d "%~dp0"
pwsh -NoProfile -File "%~dp0tools\Release.ps1" -Upload -SyncGit -Interactive
if errorlevel 1 echo Update stopped. Read the error above before retrying.
pause
