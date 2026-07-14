<#
.SYNOPSIS
  Snapshot a live install config into workspace config-history and optionally git-commit.

.PARAMETER Install
  Key from roots.json (e.g. EscapeFromTarkov)

.PARAMETER RelativePath
  Path under install root using forward slashes (e.g. SPT/SPT_Data/configs/pmc.json)

.PARAMETER Summary
  Short change / baseline description (stored in META + commit subject)

.PARAMETER Commit
  If set, git add + commit in config-history repo

.PARAMETER SourceFile
  Optional override of the file to copy (default: Join-Path install root RelativePath)
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $Install,

    [Parameter(Mandatory = $true)]
    [string] $RelativePath,

    [Parameter(Mandatory = $true)]
    [string] $Summary,

    [switch] $Commit,

    [string] $SourceFile
)

$ErrorActionPreference = "Stop"

$historyRoot = Split-Path -Parent $PSScriptRoot
$rootsPath = Join-Path $historyRoot "roots.json"
if (-not (Test-Path $rootsPath)) {
    throw "Missing roots.json at $rootsPath"
}

$roots = Get-Content -Raw $rootsPath | ConvertFrom-Json
$installEntry = $roots.installs.$Install
if (-not $installEntry) {
    throw "Unknown install '$Install'. Keys: $($roots.installs.PSObject.Properties.Name -join ', ')"
}

$relativeNorm = ($RelativePath -replace '\\', '/').Trim('/')
$fileName = Split-Path $relativeNorm -Leaf
$trackedDir = Join-Path $historyRoot (Join-Path $Install ($relativeNorm -replace '/', [IO.Path]::DirectorySeparatorChar))
$versionsDir = Join-Path $trackedDir "versions"
New-Item -ItemType Directory -Force -Path $versionsDir | Out-Null

if (-not $SourceFile) {
    $SourceFile = Join-Path $installEntry.absolute_root ($relativeNorm -replace '/', [IO.Path]::DirectorySeparatorChar)
}
if (-not (Test-Path -LiteralPath $SourceFile)) {
    throw "Source file not found: $SourceFile"
}

$existing = @(Get-ChildItem -Path $versionsDir -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^v(\d+)_' } |
    ForEach-Object { [int]($_.Name -replace '^v(\d+)_.*', '$1') })
$nextNum = if ($existing.Count -eq 0) { 1 } else { [int](($existing | Measure-Object -Maximum).Maximum) + 1 }
$ts = Get-Date
$versionId = "v{0}_{1}" -f $nextNum.ToString("000"), $ts.ToString("yyyyMMdd_HHmmss")
$destDir = Join-Path $versionsDir $versionId
New-Item -ItemType Directory -Force -Path $destDir | Out-Null

Copy-Item -LiteralPath $SourceFile -Destination (Join-Path $destDir $fileName) -Force

$meta = [ordered]@{
    version            = $nextNum
    version_id         = $versionId
    timestamp_local    = $ts.ToString("yyyy-MM-ddTHH:mm:ss")
    install            = $Install
    relative_path      = $relativeNorm
    source_absolute    = [IO.Path]::GetFullPath($SourceFile)
    change_summary     = $Summary
    restored_from      = $null
}
$meta | ConvertTo-Json -Depth 5 | Set-Content -Encoding utf8 (Join-Path $destDir "META.json")

$versionsMd = Join-Path $trackedDir "VERSIONS.md"
if (-not (Test-Path $versionsMd)) {
    @"
# History: ``$relativeNorm``

**Install:** ``$Install``
**Live:** ``$($installEntry.absolute_root)\$(($relativeNorm -replace '/', '\'))``

| Version | Folder | When (local) | Notes |
|---------|--------|--------------|-------|
"@ | Set-Content -Encoding utf8 $versionsMd
}

$note = ($Summary -replace '\|', '/').Trim()
$row = "| v$nextNum | ``$versionId`` | $($ts.ToString('yyyy-MM-dd HH:mm:ss')) | $note |"
Add-Content -Encoding utf8 $versionsMd $row

Write-Host "Snapshot: $destDir"

if ($Commit) {
    Push-Location $historyRoot
    try {
        if (-not (Test-Path (Join-Path $historyRoot ".git"))) {
            git init | Out-Null
        }
        $relForGit = Join-Path $Install ($relativeNorm -replace '/', [IO.Path]::DirectorySeparatorChar)
        git add -- $relForGit
        $subject = "chore(config): $Install $fileName v$nextNum — $($Summary.Substring(0, [Math]::Min(40, $Summary.Length)))"
        if ($subject.Length -gt 72) { $subject = $subject.Substring(0, 72).TrimEnd() }
        $body = @"
$subject

WHY: Preserve historical backup of live config before/after change
WHAT:
 - [$relativeNorm] snapshot $versionId
 - [VERSIONS.md] append v$nextNum
IMPACT: Workspace history only; live game file unchanged by this commit

---
AI-Assisted: Yes
Model: Cursor Grok 4.5
IDE: Cursor
Time Investment:
 - AI Time: 1 min
 - Human Time: 0 min
 - Total: 1 min
Tokens: n/a
"@
        git commit -m $body
        git status -sb
    }
    finally {
        Pop-Location
    }
}
