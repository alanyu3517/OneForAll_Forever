@echo off
cd /d "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File "%~dp0tools\Release.ps1" -Upload -SyncGit -Interactive
if errorlevel 1 echo Update stopped. Read the error above before retrying.
pause
