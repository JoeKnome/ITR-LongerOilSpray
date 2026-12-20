#Requires -Version 5.1
<#
.SYNOPSIS
  Sync src/ into the game's LuaMods/<ModName> folder for testing.

.DESCRIPTION
  Repo:  src/scripts/*  src/enabled.txt  src/config.lua
  Game:  <LuaMods>/<ModName>/Scripts/*  enabled.txt  config.lua

  Copies the dev config.lua as-is (debugLogs/probe on). Ensures mods.txt has
  "<ModName> : 1". Nothing outside src/ is copied.

.PARAMETER LuaMods
  Override the LuaMods path (else local.paths.psd1, then env ITR_LUAMODS).
.PARAMETER WhatIf
  Print what would happen without writing.
#>
[CmdletBinding()]
param(
    [string] $LuaMods,
    [switch] $WhatIf
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "Common.ps1")

$modName = $script:ModInfo.Name
$srcRoot = Join-Path $script:RepoRoot "src"
$srcScripts = Join-Path $srcRoot "scripts"
if (-not (Test-Path $srcScripts)) { throw "Missing mod scripts folder: $srcScripts" }

$LuaMods = Get-LuaModsPath -LuaMods $LuaMods
$destRoot = Join-Path $LuaMods $modName
$destScripts = Join-Path $destRoot "Scripts"

Write-Host "Deploy $($script:ModInfo.DisplayName) v$(Get-ModVersion)"
Write-Host "  from: $srcRoot"
Write-Host "  to:   $destRoot"

if ($WhatIf) {
    Write-Host "WhatIf: would mirror scripts to Scripts, copy src root files, update mods.txt"
    return
}

New-Item -ItemType Directory -Force -Path $destScripts | Out-Null

$robolog = Join-Path $env:TEMP "$modName-deploy.log"
& robocopy $srcScripts $destScripts /MIR /NFL /NDL /NJH /NJS /NP /R:1 /W:1 /LOG:$robolog | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE (see $robolog)" }

# enabled.txt, config.lua and any other files at src root.
Get-ChildItem -Path $srcRoot -File -Force | ForEach-Object {
    Copy-Item -Force $_.FullName (Join-Path $destRoot $_.Name)
}
if (-not (Test-Path (Join-Path $destRoot "enabled.txt"))) {
    New-Item -ItemType File -Force -Path (Join-Path $destRoot "enabled.txt") | Out-Null
}

$modsTxt = Join-Path $LuaMods "mods.txt"
if (Test-Path $modsTxt) {
    $pattern = '^\s*' + [regex]::Escape($modName) + '\s*:'
    $lines = @(Get-Content $modsTxt)
    if ($lines | Where-Object { $_ -match $pattern }) {
        $lines = $lines | ForEach-Object { if ($_ -match $pattern) { "$modName : 1" } else { $_ } }
    } else {
        # Insert before the built-in keybinds block if present, else append.
        $out = New-Object System.Collections.Generic.List[string]
        $inserted = $false
        foreach ($line in $lines) {
            if (-not $inserted -and $line -match '^\s*;\s*Built-in keybinds') {
                $out.Add("$modName : 1"); $out.Add(""); $inserted = $true
            }
            $out.Add($line)
        }
        if (-not $inserted) { $out.Add("$modName : 1") }
        $lines = $out
    }
    Set-Content -Path $modsTxt -Value $lines -Encoding UTF8
    Write-Host "  mods.txt: $modName : 1"
} else {
    Write-Host "  mods.txt not found (enabled.txt alone may still load the mod)"
}

Write-Host "Done. In game: UE4SS 'Restart All Mods', or Ctrl+R with hot reload enabled."
