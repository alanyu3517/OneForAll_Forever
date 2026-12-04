#Requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'tools/Release.Common.psm1') -Force
function Assert-True($Condition, [string]$Message) { if (!$Condition) { throw "FAIL: $Message" } }
function Assert-Throws([scriptblock]$Action, [string]$Message) {
    $threw = $false
    try { & $Action } catch { $threw = $true }
    Assert-True $threw $Message
}
# All test files live under this generated, ignored workspace directory.
$testRoot = Join-Path $root ('.local/tests-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
try {
    $settings = Get-ReleaseSettings -Root $root
    $version = Get-PackVersion -PackDirectory (Join-Path $root 'OneForAll_zhTW')
    Assert-True ($version -eq '1.0.12' -or $version -match '^\d+\.\d+\.\d+$') 'numeric source version'
    $metadata = New-UploadMetadata -Settings $settings -Version $version -Changelog '繁中測試'
    $roundTrip = $metadata | ConvertTo-Json -Depth 10 | ConvertFrom-Json
    Assert-True ($roundTrip.isMarkedForManualRelease -eq $true) 'manual release must remain enabled'
    Assert-True ($roundTrip.relations.projects[0].projectID -eq 1714201) 'correct required project'
    Assert-True ($roundTrip.relations.projects[0].projectID -is [int]) 'API relation projectID must be a JSON integer'
    Assert-True ($roundTrip.relations.projects[0].type -eq 'requiredDependency') 'required dependency type'
    Assert-True ($roundTrip.changelog -ceq '繁中測試') 'UTF-8 metadata'
    Assert-True ($roundTrip.gameVersionNames[0] -eq '1.60.1') 'Forever game version'

    $badConfigRoot = Join-Path $testRoot 'bad-config'
    New-Item -ItemType Directory -Path $badConfigRoot | Out-Null
    '{"projectId":1}' | Set-Content -LiteralPath (Join-Path $badConfigRoot 'release.config.json')
    Assert-Throws { Get-ReleaseSettings -Root $badConfigRoot } 'reject wrong upload project'

    $pack = Join-Path $testRoot 'OneForAll_zhTW'
    New-Item -ItemType Directory -Path $pack | Out-Null
    '## Version: 1.2.3' | Set-Content -LiteralPath (Join-Path $pack 'OneForAll_zhTW.toc')
    Assert-True ((Get-PackVersion -PackDirectory $pack) -eq '1.2.3') 'read fixture version'
    '## Version: 1.2.3', '## Version: 1.2.4' | Set-Content -LiteralPath (Join-Path $pack 'OneForAll_zhTW.toc')
    Assert-Throws { Get-PackVersion -PackDirectory $pack } 'reject duplicate versions'
    '## Version: 1.2.3' | Set-Content -LiteralPath (Join-Path $pack 'OneForAll_zhTW.toc')
    'original source' | Set-Content -LiteralPath (Join-Path $pack 'example.lua')
    $zip = Join-Path $testRoot 'test.zip'
    $fixtureArchive = [IO.Compression.ZipFile]::Open($zip, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in Get-ChildItem -LiteralPath $pack -File) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($fixtureArchive, $file.FullName, "OneForAll_zhTW/$($file.Name)")
        }
    } finally { $fixtureArchive.Dispose() }
    Assert-PackArchive -PackDirectory $pack -ArchivePath $zip
    $actualPack = Join-Path $root 'OneForAll_zhTW'
    $packaged = & (Join-Path $root 'tools/Package.ps1') -PackDirectory $actualPack -OutputDirectory (Join-Path $testRoot 'packaged')
    Assert-PackArchive -PackDirectory $actualPack -ArchivePath $packaged
    'changed source' | Set-Content -LiteralPath (Join-Path $pack 'example.lua')
    Assert-Throws { Assert-PackArchive -PackDirectory $pack -ArchivePath $zip } 'reject stale ZIP after source changes'
    'original source' | Set-Content -LiteralPath (Join-Path $pack 'example.lua')
    'extra' | Set-Content -LiteralPath (Join-Path $pack 'extra.lua')
    Assert-Throws { Assert-PackArchive -PackDirectory $pack -ArchivePath $zip } 'reject missing ZIP entries'

    # Fake transport exercises the actual multipart construction; it never opens a socket.
    if (!('ReleaseTestHandler' -as [type])) {
        $handlerSource = @'
using System;
using System.Net;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;
public sealed class ReleaseTestHandler : HttpMessageHandler {
    public HttpStatusCode Status = HttpStatusCode.OK;
    public string ResponseBody = "{\"id\":123456}";
    public int Calls;
    public string SeenUri;
    public string SeenToken;
    public byte[] SeenBody;
    public bool SimulateTimeout;
    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken) {
        Calls++;
        SeenUri = request.RequestUri.ToString();
        SeenToken = string.Join("", request.Headers.GetValues("X-Api-Token"));
        SeenBody = await request.Content.ReadAsByteArrayAsync();
        if (SimulateTimeout) throw new TaskCanceledException("test timeout");
        return new HttpResponseMessage(Status) { Content = new StringContent(ResponseBody) };
    }
}
'@
        if ($PSVersionTable.PSVersion.Major -lt 6) {
            Add-Type -TypeDefinition $handlerSource -ReferencedAssemblies 'System.Net.Http', 'System', 'System.Core'
        } else { Add-Type -TypeDefinition $handlerSource }
    }
    $dummy = ConvertTo-SecureString 'dummy-test-token-not-a-real-credential' -AsPlainText -Force
    try {
        $transport = [ReleaseTestHandler]::new()
        $returnedId = Send-CurseForgeUpload -ProjectId 1835763 -ArchivePath $zip -MetadataJson ($metadata | ConvertTo-Json -Depth 10) -Token $dummy -HttpHandler $transport
        Assert-True ($returnedId -eq 123456 -and $transport.Calls -eq 1) 'successful response file ID'
        Assert-True ($transport.SeenUri -ceq 'https://wow.curseforge.com/api/projects/1835763/upload-file') 'fixed HTTPS upload endpoint'
        Assert-True ($transport.SeenToken -ceq 'dummy-test-token-not-a-real-credential') 'API token header'
        $multipart = [Text.Encoding]::UTF8.GetString($transport.SeenBody)
        Assert-True ($multipart.Contains('name=metadata') -and $multipart.Contains('name=file')) 'multipart fields'
        Assert-True ($multipart.Contains('繁中測試') -and $multipart -match '"isMarkedForManualRelease"\s*:\s*true') 'UTF-8 changelog and manual release in request'
        Assert-True (!$multipart.Contains('dummy-test-token')) 'token excluded from request body'
        $transport = [ReleaseTestHandler]::new()
        $transport.Status = [Net.HttpStatusCode]::BadRequest
        $transport.ResponseBody = '{"errorMessage":"Expected Integer. dummy-test-token-not-a-real-credential"}'
        $failure = $null
        try { Send-CurseForgeUpload -ProjectId 1835763 -ArchivePath $zip -MetadataJson '{}' -Token $dummy -HttpHandler $transport }
        catch { $failure = Get-CurseForgeFailureDetails -ErrorRecord $_ }
        Assert-True ($null -ne $failure) 'structured HTTP failure must be available'
        Assert-True ($failure.httpStatus -eq 400 -and $failure.outcome -eq 'rejected') 'HTTP 400 is recorded as rejected'
        Assert-True ($failure.message.Contains('Expected Integer') -and !$failure.message.Contains('dummy-test-token')) 'useful API error without token exposure'
        Assert-True ($transport.Calls -eq 1) 'no automatic retry after validation rejection'
        foreach ($scenario in @('http-error', 'missing-id', 'timeout')) {
            $transport = [ReleaseTestHandler]::new()
            switch ($scenario) {
                'http-error' { $transport.Status = [Net.HttpStatusCode]::Forbidden }
                'missing-id' { $transport.ResponseBody = '{}' }
                'timeout' { $transport.SimulateTimeout = $true }
            }
            Assert-Throws { Send-CurseForgeUpload -ProjectId 1835763 -ArchivePath $zip -MetadataJson '{}' -Token $dummy -HttpHandler $transport } "stop on $scenario"
            Assert-True ($transport.Calls -eq 1) "no retry on $scenario"
        }
    } finally { $dummy.Dispose() }

    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $dummy = ConvertTo-SecureString 'dummy-test-token-not-a-real-credential' -AsPlainText -Force
        try {
            Save-CurseForgeToken -Root $testRoot -Token $dummy
            $raw = Get-Content -LiteralPath (Join-Path $testRoot '.local/curseforge-token.clixml') -Raw
            Assert-True (!$raw.Contains('dummy-test-token')) 'token must not be plaintext on disk'
            $restored = Get-CurseForgeToken -Root $testRoot
            try { Assert-True ([Net.NetworkCredential]::new('', $restored).Password -ceq 'dummy-test-token-not-a-real-credential') 'DPAPI round trip' }
            finally { $restored.Dispose() }
            Assert-Throws { Send-CurseForgeUpload -ProjectId 1 -ArchivePath $zip -MetadataJson '{}' -Token $dummy } 'wrong project blocked before network'
        } finally { $dummy.Dispose() }
    }
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root 'tools') -Recurse -File | Where-Object { $_.Extension -in @('.ps1', '.psm1') }) {
        $parseErrors = $null; $parseTokens = $null
        [void][Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$parseTokens, [ref]$parseErrors)
        Assert-True (@($parseErrors).Count -eq 0) "PowerShell parse: $($file.Name)"
    }
    Write-Host 'PASS: metadata, version checks, ZIP mismatch rejection, multipart transport, error/no-retry behavior, DPAPI and PowerShell parsing. No network uploads.'
} finally {
    $resolvedTest = [IO.Path]::GetFullPath($testRoot)
    $expectedParent = [IO.Path]::GetFullPath((Join-Path $root '.local')) + [IO.Path]::DirectorySeparatorChar
    if (!$resolvedTest.StartsWith($expectedParent, [StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe test cleanup path.' }
    Remove-Item -LiteralPath $resolvedTest -Recurse -Force
}
