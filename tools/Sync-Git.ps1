#Requires -Version 5.1
param([switch]$LocalOnly)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Release.Common.psm1') -Force
$root = Split-Path $PSScriptRoot -Parent
$settings = Get-ReleaseSettings -Root $root
Push-Location $root
try {
    $branch = & git branch --show-current
    if ($LASTEXITCODE -ne 0 -or $branch -cne $settings.gitBranch) { throw "Expected branch $($settings.gitBranch). No Git changes made." }
    $remote = & git remote get-url origin
    if ($LASTEXITCODE -ne 0 -or $remote -cne 'https://github.com/alanyu3517/OneForAll_Forever.git') { throw 'Unexpected origin URL.' }
    # Explicit paths keep old workspace files, output and local secrets out of commits.
    $paths = @('OneForAll_zhTW', 'tools', 'tests', 'releases', 'README.md', 'AGENTS.md', 'LICENSE', 'package.json', 'package-lock.json', 'release.config.json', 'release.local.example.json', '.gitignore', '.gitattributes', 'Prepare-Release.cmd', 'Setup-CurseForge.cmd', 'Update-CurseForge.cmd', 'Update-All.cmd', 'Sync-Git.cmd')
    & git add -- @paths
    if ($LASTEXITCODE -ne 0) { throw 'Git add failed.' }
    $staged = @(& git diff --cached --name-only)
    if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect staged changes.' }
    foreach ($file in $staged) {
        if ($file -match '(^|/)(\.local|node_modules|output|dist)/|release\.local\.json|\.clixml$|\.env|token.*\.xml$') { throw "Local/private file staged: $file" }
        $allowed = $paths | Where-Object { $file -ceq $_ -or $file.StartsWith($_ + '/', [StringComparison]::Ordinal) }
        if (!$allowed) { throw "Unexpected staged file: $file. Review it before committing." }
    }
    if ($staged.Count -gt 0) {
        $version = Get-PackVersion -PackDirectory (Join-Path $root 'OneForAll_zhTW')
        & git commit -m "Update standalone zhTW $version and release tools"
        if ($LASTEXITCODE -ne 0) { throw 'Git commit failed.' }
    }
    if (!$LocalOnly) {
        # Normal fast-forward push only; never force or change the main branch.
        & git push --set-upstream origin "HEAD:refs/heads/$($settings.gitBranch)"
        if ($LASTEXITCODE -ne 0) { throw 'Git push failed. Local commit is retained; authenticate Git and retry Sync-Git.cmd.' }
    }
    Write-Host "Git 完成：$($settings.gitBranch)"
} finally { Pop-Location }
