#Requires -Version 7.0
param()
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Release.Common.psm1') -Force
$root = Split-Path $PSScriptRoot -Parent
Write-Host '在 https://www.curseforge.com/account/api-tokens 建立上傳 Token。'
Write-Host '貼入下方安全輸入欄；Token 不會顯示或寫入 Git。'
$token = Read-Host 'CurseForge API Token' -AsSecureString
try { Save-CurseForgeToken -Root $root -Token $token }
finally { $token.Dispose() }
Write-Host '已加密儲存。之後雙擊 Update-CurseForge.cmd 即可驗證、打包及上傳待手動發布版本。'
