@echo off
cd /d "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File "%~dp0tools\Release.ps1" -Interactive
if errorlevel 1 echo Release preparation failed. Read the error above.
pause
