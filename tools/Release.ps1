#Requires -Version 5.1
param([switch]$Upload, [switch]$SyncGit, [switch]$Interactive)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Release.Common.psm1') -Force
$root = Split-Path $PSScriptRoot -Parent
$settings = Get-ReleaseSettings -Root $root
$pack = Join-Path $root 'OneForAll_zhTW'
$version = Get-PackVersion -PackDirectory $pack
$notesPath = Join-Path $root "releases/$version.md"
if (!(Test-Path -LiteralPath $notesPath)) { throw "Missing release notes: $notesPath" }
if (!(Test-Path -LiteralPath (Join-Path $root 'release.local.json'))) {
    if (!$Interactive) { throw 'Copy release.local.example.json to release.local.json and set hostDirectory.' }
    $hostDirectory = Read-Host '原版 OneForAll 資料夾（包含 OneForAll.toc）'
    @{ hostDirectory = $hostDirectory } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $root 'release.local.json') -Encoding utf8
}
Push-Location $root
try {
    if (!(Test-Path -LiteralPath (Join-Path $root 'node_modules/fengari/package.json'))) {
        Write-Host '首次使用：安裝鎖定版本的驗證依賴。'
        & npm.cmd ci --ignore-scripts --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw 'npm ci failed.' }
    }
    & node (Join-Path $PSScriptRoot 'validate.cjs') $pack
    if ($LASTEXITCODE -ne 0) { throw 'Validation failed. Nothing uploaded.' }
    $destination = Join-Path $root "output/releases/$version"
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    $zipPath = Join-Path $destination "OneForAll_zhTW-$version.zip"
    if (!(Test-Path -LiteralPath $zipPath)) {
        & (Join-Path $PSScriptRoot 'Package.ps1') -PackDirectory $pack -OutputDirectory $destination
    }
    Assert-PackArchive -PackDirectory $pack -ArchivePath $zipPath
    $hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
    $metadata = New-UploadMetadata -Settings $settings -Version $version -Changelog (Get-Content -LiteralPath $notesPath -Raw -Encoding UTF8)
    $metadataJson = $metadata | ConvertTo-Json -Depth 10
    $metadataJson | Set-Content -LiteralPath (Join-Path $destination 'curseforge-metadata.json') -Encoding utf8
    "$hash  $([IO.Path]::GetFileName($zipPath))" | Set-Content -LiteralPath ($zipPath + '.sha256') -Encoding ascii
    Write-Host "已驗證：$zipPath"
    Write-Host "CurseForge 專案：$($settings.projectId)；審核通過後：手動發布"
    if ($SyncGit) {
        & (Join-Path $PSScriptRoot 'Sync-Git.ps1')
        if ($LASTEXITCODE -ne 0) { throw 'Git sync failed. Nothing uploaded.' }
    }
    if (!$Upload) { Write-Host '準備完成，未上傳。'; return }
    $receiptPath = Join-Path $root ".local/upload-$($settings.projectId)-$version.json"
    if (Test-Path -LiteralPath $receiptPath) {
        $prior = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($prior.status -eq 'uploaded' -and $prior.sha256 -eq $hash) {
            Write-Host "此版本已上傳：File ID $($prior.fileId)；未重複上傳。"
            return
        }
        throw "Existing upload record requires review: $receiptPath. Check Files in the dashboard before retrying."
    }
    if ($Interactive -and !(Test-Path -LiteralPath (Join-Path $root '.local/curseforge-token.clixml'))) {
        & (Join-Path $PSScriptRoot 'Setup-CurseForge.ps1')
    }
    $token = Get-CurseForgeToken -Root $root
    $receipt = [ordered]@{ projectId = $settings.projectId; version = $version; sha256 = $hash; status = 'sending'; startedUtc = [DateTime]::UtcNow.ToString('o') }
    New-Item -ItemType Directory -Path (Join-Path $root '.local') -Force | Out-Null
    $receipt | ConvertTo-Json | Set-Content -LiteralPath $receiptPath -Encoding utf8
    try {
        $id = Send-CurseForgeUpload -ProjectId $settings.projectId -ArchivePath $zipPath -MetadataJson $metadataJson -Token $token
        $receipt.status = 'uploaded'
        $receipt['fileId'] = $id
        $receipt['manualRelease'] = $true
        $receipt | ConvertTo-Json | Set-Content -LiteralPath $receiptPath -Encoding utf8
        Write-Host "上傳成功：File ID $id。審核通過後，請到 Files 手動發布。"
        Write-Host "https://authors.curseforge.com/#/projects/$($settings.projectId)/files"
    } catch {
        $details = Get-CurseForgeFailureDetails -ErrorRecord $_
        $receipt.status = $details.outcome
        $receipt['failure'] = $details
        $receipt | ConvertTo-Json | Set-Content -LiteralPath $receiptPath -Encoding utf8
        throw ($details.message + " No automatic retry. Details saved to $receiptPath")
    } finally { $token.Dispose() }
} finally { Pop-Location }
