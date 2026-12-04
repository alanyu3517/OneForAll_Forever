@echo off
cd /d "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File "%~dp0tools\Sync-Git.ps1"
if errorlevel 1 echo Git sync stopped. Read the error above.
pause
