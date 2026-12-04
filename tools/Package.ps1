param(
    [Parameter(Mandatory)][string]$PackDirectory,
    [Parameter(Mandatory)][string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSHOME 'Modules/Microsoft.PowerShell.Utility/Microsoft.PowerShell.Utility.psd1') -Global
$pack = Get-Item -LiteralPath $PackDirectory
if (!$pack.PSIsContainer -or $pack.Name -cne 'OneForAll_zhTW') {
    throw 'PackDirectory must be the OneForAll_zhTW folder.'
}

$toc = Join-Path $pack.FullName 'OneForAll_zhTW.toc'
$metadata = Get-Content -LiteralPath $toc
$versionLine = @($metadata | Where-Object { $_ -match '^## Version:\s*\d+\.\d+\.\d+\s*$' })
if ($versionLine.Count -ne 1) { throw 'Expected one numeric version in the TOC.' }
if (!($metadata -match '^## Dependencies:\s*OneForAll\s*$')) {
    throw 'The TOC must declare OneForAll as a dependency.'
}
$version = ($versionLine[0] -split ':', 2)[1].Trim()
$required = @('Init.lua', 'zhTW.lua', 'Names_zhTW.lua', 'LocaleAdapter.lua',
    'LICENSE', 'CHANGES.txt', 'THIRD_PARTY_LICENSES.txt', 'QUESTIEDB-LICENSE.md')
$files = @(Get-ChildItem -LiteralPath $pack.FullName -Force)
if ($files | Where-Object { $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }) {
    throw 'Package the flat standalone addon folder. It must contain only regular files.'
}
foreach ($name in $required) {
    if ($files.Name -cnotcontains $name) { throw "Missing pack file: $name" }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$output = New-Item -ItemType Directory -Path $OutputDirectory -Force
$destination = Join-Path $output.FullName "OneForAll_zhTW-$version.zip"
if (Test-Path -LiteralPath $destination) { throw "ZIP already exists: $destination" }
$temporary = Join-Path $output.FullName ([guid]::NewGuid().ToString() + '.tmp')
try {
    # .NET Framework's CreateFromDirectory uses backslashes on Windows.
    # Write portable forward-slash entries explicitly on both PowerShell 5.1 and 7.
    $created = [IO.Compression.ZipFile]::Open($temporary, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $files) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $created, $file.FullName, "OneForAll_zhTW/$($file.Name)", [IO.Compression.CompressionLevel]::Optimal
            )
        }
    } finally { $created.Dispose() }
    $archive = [IO.Compression.ZipFile]::OpenRead($temporary)
    try {
        if ($archive.Entries.Count -ne $files.Count) { throw 'Unexpected ZIP entry count.' }
        foreach ($file in $files) {
            $entry = $archive.GetEntry("OneForAll_zhTW/$($file.Name)")
            if (!$entry) { throw "ZIP entry missing: $($file.Name)" }
            $stream = $entry.Open()
            try {
                if ((Get-FileHash -InputStream $stream).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) {
                    throw "ZIP entry differs from source: $($file.Name)"
                }
            } finally { $stream.Dispose() }
        }
    } finally { $archive.Dispose() }
    [IO.File]::Move($temporary, $destination)
} finally {
    if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
}
Write-Output $destination
