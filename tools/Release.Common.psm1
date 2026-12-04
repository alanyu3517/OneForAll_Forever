Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSHOME 'Modules/Microsoft.PowerShell.Utility/Microsoft.PowerShell.Utility.psd1') -Global
Import-Module (Join-Path $PSHOME 'Modules/Microsoft.PowerShell.Security/Microsoft.PowerShell.Security.psd1') -Global
Add-Type -AssemblyName System.Net.Http
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-ReleaseSettings {
    param([Parameter(Mandatory)][string]$Root)
    $config = Get-Content -LiteralPath (Join-Path $Root 'release.config.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($config.projectId -ne 1835763) { throw 'Unexpected CurseForge project ID; expected 1835763.' }
    if ($config.releaseType -notin @('alpha', 'beta', 'release')) { throw 'Invalid releaseType.' }
    if (@($config.gameVersionNames).Count -eq 0) { throw 'Configure supported gameVersionNames first.' }
    return $config
}

function Get-PackVersion {
    param([Parameter(Mandatory)][string]$PackDirectory)
    $toc = Get-Content -LiteralPath (Join-Path $PackDirectory 'OneForAll_zhTW.toc') -Raw -Encoding UTF8
    $matchesFound = [regex]::Matches($toc, '(?m)^## Version:\s*(\d+\.\d+\.\d+)\s*$')
    if ($matchesFound.Count -ne 1) { throw 'Expected one numeric TOC version.' }
    return $matchesFound[0].Groups[1].Value
}

function Assert-PackArchive {
    param([Parameter(Mandatory)][string]$PackDirectory, [Parameter(Mandatory)][string]$ArchivePath)
    $files = @(Get-ChildItem -LiteralPath $PackDirectory -Force)
    if ($files | Where-Object { $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }) {
        throw 'The pack must contain regular files only.'
    }
    $archive = [IO.Compression.ZipFile]::OpenRead($ArchivePath)
    try {
        if ($archive.Entries.Count -ne $files.Count) { throw 'ZIP entry count differs from source. Bump the version for changed files.' }
        foreach ($file in $files) {
            $entry = $archive.GetEntry("OneForAll_zhTW/$($file.Name)")
            if (!$entry) { throw "ZIP entry missing: $($file.Name)" }
            $stream = $entry.Open()
            try {
                if ((Get-FileHash -InputStream $stream).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) {
                    throw "ZIP differs from source: $($file.Name). Bump the version for changed files."
                }
            } finally { $stream.Dispose() }
        }
    } finally { $archive.Dispose() }
}

function New-UploadMetadata {
    param([Parameter(Mandatory)]$Settings, [Parameter(Mandatory)][string]$Version, [Parameter(Mandatory)][string]$Changelog)
    return [ordered]@{
        changelog = $Changelog
        changelogType = 'markdown'
        displayName = "OneForAll zhTW $Version (OneForAll $($Settings.hostVersion))"
        gameVersionNames = @($Settings.gameVersionNames)
        releaseType = $Settings.releaseType
        isMarkedForManualRelease = $true
        relations = @{ projects = @($Settings.dependency) }
    }
}

function Save-CurseForgeToken {
    param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][Security.SecureString]$Token)
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'Token storage uses Windows DPAPI. Run this on Windows.' }
    if ($Token.Length -eq 0) { throw 'Token cannot be empty.' }
    $directory = Join-Path $Root '.local'
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    # Export-Clixml encrypts SecureString with Windows DPAPI for this user/machine.
    $Token | Export-Clixml -LiteralPath (Join-Path $directory 'curseforge-token.clixml')
}

function Get-CurseForgeToken {
    param([Parameter(Mandatory)][string]$Root)
    $path = Join-Path $Root '.local/curseforge-token.clixml'
    if (!(Test-Path -LiteralPath $path)) { throw 'No API token saved. Run Setup-CurseForge.cmd first.' }
    $secure = Import-Clixml -LiteralPath $path
    if ($secure -isnot [Security.SecureString] -or $secure.Length -eq 0) { throw 'Invalid saved token. Run Setup-CurseForge.cmd again.' }
    return $secure
}

function Send-CurseForgeUpload {
    param(
        [Parameter(Mandatory)][int]$ProjectId,
        [Parameter(Mandatory)][string]$ArchivePath,
        [Parameter(Mandatory)][string]$MetadataJson,
        [Parameter(Mandatory)][Security.SecureString]$Token,
        [Net.Http.HttpMessageHandler]$HttpHandler
    )
    if ($ProjectId -ne 1835763) { throw 'Refusing an unexpected project ID.' }
    $handler = $HttpHandler
    if (!$handler) {
        $handler = [Net.Http.HttpClientHandler]::new()
        $handler.AllowAutoRedirect = $false
    }
    $client = [Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromMinutes(3)
    $form = [Net.Http.MultipartFormDataContent]::new()
    $request = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Post, "https://wow.curseforge.com/api/projects/$ProjectId/upload-file")
    $pointer = [IntPtr]::Zero
    try {
        $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Token)
        $plainToken = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
        [void]$request.Headers.TryAddWithoutValidation('X-Api-Token', $plainToken)
        $plainToken = $null
        $form.Add([Net.Http.StringContent]::new($MetadataJson, [Text.Encoding]::UTF8, 'application/json'), 'metadata')
        $content = [Net.Http.StreamContent]::new([IO.File]::OpenRead($ArchivePath))
        $content.Headers.ContentType = [Net.Http.Headers.MediaTypeHeaderValue]::new('application/zip')
        $form.Add($content, 'file', [IO.Path]::GetFileName($ArchivePath))
        $request.Content = $form
        # Never retry this POST automatically: a timed-out upload may have succeeded.
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        try {
            if (!$response.IsSuccessStatusCode) {
                throw "CurseForge returned HTTP $([int]$response.StatusCode). No automatic retry; check the dashboard."
            }
            $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
            if (!$body.id -or [long]$body.id -le 0) { throw 'No valid file ID returned. Check the dashboard before retrying.' }
            return [long]$body.id
        } finally { $response.Dispose() }
    } finally {
        if ($pointer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
        $request.Dispose()
        $form.Dispose()
        $client.Dispose()
    }
}

Export-ModuleMember -Function Get-ReleaseSettings, Get-PackVersion, Assert-PackArchive, New-UploadMetadata, Save-CurseForgeToken, Get-CurseForgeToken, Send-CurseForgeUpload
