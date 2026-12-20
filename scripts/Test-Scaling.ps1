#Requires -Version 5.1
<#
.SYNOPSIS
  Unit tests for src/scripts/scaling.lua and config_store.lua (pure Lua, no game).

.DESCRIPTION
  Needs a `lua` (5.3/5.4) executable on PATH. Without one it prints SKIP and
  exits 0, so it never blocks a release on a machine without Lua.
  Install option: `winget install DEVCOM.Lua`.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "Common.ps1")

$lua = Get-Command lua, lua5.4, lua54 -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $lua) {
    Write-Host "SKIP: no lua executable on PATH (winget install DEVCOM.Lua)"
    exit 0
}

$scripts = (Join-Path $script:RepoRoot "src\scripts").Replace("\", "/")
$tmpDir = Join-Path $env:TEMP "$($script:ModInfo.Name)-tests"
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
$cfgPath = (Join-Path $tmpDir "config.lua").Replace("\", "/")
$testFile = Join-Path $tmpDir "test_scaling.lua"

@"
package.path = [[$scripts/?.lua;]] .. package.path
package.preload["paths"] = function()
  return { configFile = function() return [[$cfgPath]] end }
end

local S = require("scaling")
local function eq(a, b, msg) assert(math.abs(a - b) < 1e-9, (msg or "") .. ": got " .. tostring(a) .. " want " .. tostring(b)) end

-- sanitizeMultiplier
eq(S.sanitizeMultiplier(3), 3, "plain")
eq(S.sanitizeMultiplier("2.5"), 2.5, "string number")
eq(S.sanitizeMultiplier(nil), 1, "nil -> vanilla")
eq(S.sanitizeMultiplier(0.5), 1, "below 1 -> vanilla")
eq(S.sanitizeMultiplier(1e6), 100, "clamped high")
eq(S.sanitizeMultiplier(0/0), 1, "NaN -> vanilla")

-- scaleDelta
eq(S.scaleDelta(-0.3, 3), -0.1, "loss scaled")
eq(S.scaleDelta(0.3, 3), 0.3, "gain untouched")
eq(S.scaleDelta(0, 3), 0, "zero untouched")
eq(S.scaleDelta(-0.3, 1), -0.3, "vanilla multiplier")

-- scaleSet
eq(S.scaleSet(90, 60, 3), 80, "drop scaled")
eq(S.scaleSet(60, 90, 3), 90, "rise untouched")
eq(S.scaleSet(50, 50, 3), 50, "no change")

-- config_store
local f = assert(io.open([[$cfgPath]], "w"))
f:write('return { durationMultiplier = 5, sprayTag = "Item.X", debugLogs = true, probe = false }')
f:close()
local C = require("config_store")
local cfg = C.load()
assert(cfg.status == "loaded", "status " .. cfg.status)
eq(cfg.durationMultiplier, 5, "config multiplier")
assert(cfg.sprayTag == "Item.X", "config tag")
assert(cfg.debugLogs == true and cfg.probe == false, "flags")

f = assert(io.open([[$cfgPath]], "w")); f:write("return {"); f:close()
cfg = C.load()
assert(cfg.status == "invalid", "invalid config status")
eq(cfg.durationMultiplier, 3, "default multiplier on invalid config")

print("PASS: scaling + config_store")
"@ | Set-Content -Path $testFile -Encoding ASCII

& $lua.Source $testFile
if ($LASTEXITCODE -ne 0) { throw "FAIL: Lua tests exited $LASTEXITCODE" }
