#Requires -Version 5.1
<#
.SYNOPSIS
  Build the Vortex-ready release zip: dist/<ModName>-<version>.zip

.DESCRIPTION
  Zip layout:
    README.md                 (packaging/README.md, player-facing)
    <ModName>/
      enabled.txt
      config.lua              (debugLogs = false, probe = false)
      Scripts/*.lua

  The repo config keeps dev flags on; only the packaged copy is flipped.
  Runs on Windows PowerShell 5.1 and on the GitHub windows-latest runner.

.OUTPUTS
  Writes the zip path to the pipeline (for CI).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "Common.ps1")

$modName = $script:ModInfo.Name
$srcRoot = Join-Path $script:RepoRoot "src"
$srcScripts = Join-Path $srcRoot "scripts"
$readmeSrc = Join-Path $script:RepoRoot "packaging\README.md"
$distRoot = Join-Path $script:RepoRoot "dist"
$version = Get-ModVersion

<#
.SYNOPSIS
  Throw if a required package input file is missing.
.PARAMETER Path
  File that must exist.
#>
function Assert-PackageFile {
    param([Parameter(Mandatory = $true)][string] $Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Missing required package file: $Path" }
}

<#
.SYNOPSIS
  Force a `key = true|false` line in config text to false.
.PARAMETER Text
  config.lua contents.
.PARAMETER Key
  Config key to flip.
.OUTPUTS
  [string] updated text.
#>
function Set-ConfigFlagFalse {
    param([string] $Text, [string] $Key)
    $pattern = '(?m)^(\s*' + [regex]::Escape($Key) + '\s*=\s*)(true|false)(\s*,?.*)$'
    if ($Text -notmatch $pattern) { throw "config.lua is missing a $Key = true/false line" }
    return [regex]::Replace($Text, $pattern, '${1}false${3}')
}

foreach ($f in @("enabled.txt", "config.lua")) { Assert-PackageFile (Join-Path $srcRoot $f) }
Assert-PackageFile (Join-Path $srcScripts "main.lua")
Assert-PackageFile $readmeSrc

$stageRoot = Join-Path $distRoot ".stage"
$modRoot = Join-Path $stageRoot $modName
$modScripts = Join-Path $modRoot "Scripts"
$zipPath = Join-Path $distRoot "$modName-$version.zip"

Write-Host "Package $($script:ModInfo.DisplayName) $version"
Write-Host "  zip: $zipPath"

if (Test-Path -LiteralPath $stageRoot) { Remove-Item -LiteralPath $stageRoot -Recurse -Force }
New-Item -ItemType Directory -Force -Path $modScripts | Out-Null

Copy-Item -LiteralPath (Join-Path $srcRoot "enabled.txt") -Destination (Join-Path $modRoot "enabled.txt")
Copy-Item -LiteralPath $readmeSrc -Destination (Join-Path $stageRoot "README.md")
Get-ChildItem -LiteralPath $srcScripts -Filter "*.lua" -File | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $modScripts $_.Name)
}

$configText = Get-Content -LiteralPath (Join-Path $srcRoot "config.lua") -Raw
$configText = Set-ConfigFlagFalse -Text $configText -Key "debugLogs"
$configText = Set-ConfigFlagFalse -Text $configText -Key "probe"
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText((Join-Path $modRoot "config.lua"), $configText, $utf8NoBom)

if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }

# ZIP entries need forward slashes; build entries manually.
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    Get-ChildItem -LiteralPath $stageRoot -Recurse -File | ForEach-Object {
        $entry = $_.FullName.Substring($stageRoot.Length).TrimStart("\", "/").Replace("\", "/")
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zip, $_.FullName, $entry, [System.IO.Compression.CompressionLevel]::Optimal)
    }
} finally {
    $zip.Dispose()
}
Remove-Item -LiteralPath $stageRoot -Recurse -Force

# Keep only the current version's zip in dist/.
Get-ChildItem -LiteralPath $distRoot -Filter "$modName-*.zip" -File |
    Where-Object { $_.FullName -ne $zipPath } |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }

$zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
try { $entries = @($zip.Entries | ForEach-Object { $_.FullName }) } finally { $zip.Dispose() }
foreach ($need in @("README.md", "$modName/enabled.txt", "$modName/config.lua", "$modName/Scripts/main.lua", "$modName/Scripts/version.lua")) {
    if ($entries -notcontains $need) { throw "Packaged zip is missing $need" }
}

Write-Host "  entries: $($entries.Count)"
Write-Output $zipPath
