#Requires -Version 5.1
<#
.SYNOPSIS
  Unit tests for scaling.lua, spray_tracker.lua and config_store.lua (pure Lua, no game).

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

-- scaleSet
eq(S.scaleSet(90, 60, 3), 80, "drop scaled")
eq(S.scaleSet(60, 90, 3), 90, "rise untouched")
eq(S.scaleSet(50, 50, 3), 50, "no change")

-- spray_tracker: only cans with a session are adjusted
local T = require("spray_tracker")
local t = T.new(3)
assert(t:settle("canA", 90) == nil, "no session -> no write")
assert(not t:isActive("canA"), "inactive before start")
t:start("canA", 100)
assert(t:isActive("canA") and not t:isActive("canB"), "only canA active")
eq(t:settle("canA", 97), 99, "drop 3 -> keep 1")
eq(t:settle("canA", 96), 98, "next drop measured from written value")
assert(t:settle("canA", 98) == nil, "no drop -> no write")
assert(t:settle("canB", 50) == nil, "other can untouched while canA sprays")
assert(t:settle("canA", 120) == nil, "rise (refill) passes through")
eq(t:settle("canA", 117), 119, "drop after rise uses new baseline")
local w, session = t:stop("canA", 116)
eq(w, 118, "final settle on stop")
eq(session.start, 100, "session start kept")
eq(session.refunded, 8, "refund total")
assert(not t:isActive("canA"), "inactive after stop")
assert(t:settle("canA", 100) == nil, "no write after stop")
w, session = t:stop("canA", 90)
assert(w == nil and session == nil, "stop without session")
local v = T.new(1)
v:start("c", 10)
assert(v:settle("c", 7) == nil, "vanilla multiplier never writes")

-- config_store
local f = assert(io.open([[$cfgPath]], "w"))
f:write('return { durationMultiplier = 5, debugLogs = true, probe = false }')
f:close()
local C = require("config_store")
local cfg = C.load()
assert(cfg.status == "loaded", "status " .. cfg.status)
eq(cfg.durationMultiplier, 5, "config multiplier")
assert(cfg.debugLogs == true and cfg.probe == false, "flags")

f = assert(io.open([[$cfgPath]], "w")); f:write("return {"); f:close()
cfg = C.load()
assert(cfg.status == "invalid", "invalid config status")
eq(cfg.durationMultiplier, 3, "default multiplier on invalid config")

print("PASS: scaling + spray_tracker + config_store")
"@ | Set-Content -Path $testFile -Encoding ASCII

& $lua.Source $testFile
if ($LASTEXITCODE -ne 0) { throw "FAIL: Lua tests exited $LASTEXITCODE" }
