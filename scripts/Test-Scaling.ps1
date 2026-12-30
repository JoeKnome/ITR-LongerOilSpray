#Requires -Version 5.1
<#
.SYNOPSIS
  Unit tests for scaling.lua, spray_tracker.lua, ini.lua and config_store.lua (pure Lua, no game).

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
    # winget's DEVCOM.Lua install, for shells started before it was added to PATH.
    $lua = Get-Command (Join-Path $env:LOCALAPPDATA "Programs\Lua\bin\lua.exe") -ErrorAction SilentlyContinue
}
if (-not $lua) {
    Write-Host "SKIP: no lua executable on PATH (winget install DEVCOM.Lua)"
    exit 0
}

$scripts = (Join-Path $script:RepoRoot "src\scripts").Replace("\", "/")
$tmpDir = Join-Path $env:TEMP "$($script:ModInfo.Name)-tests"
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
$cfgPath = (Join-Path $tmpDir "config.ini").Replace("\", "/")
$testFile = Join-Path $tmpDir "test_scaling.lua"

@"
package.path = [[$scripts/?.lua;]] .. package.path
package.preload["paths"] = function()
  return { configFile = function() return [[$cfgPath]] end }
end

local S = require("scaling")
local function eq(a, b, msg) assert(math.abs(a - b) < 1e-9, (msg or "") .. ": got " .. tostring(a) .. " want " .. tostring(b)) end

-- parseMultiplier: returns multiplier, warning (nil when the value is fine)
local function parsed(value, want, wantWarning, msg)
  local m, warning = S.parseMultiplier(value)
  if want == math.huge then
    assert(m == math.huge, msg .. ": got " .. tostring(m) .. " want infinite")
  else
    eq(m, want, msg)
  end
  assert((warning ~= nil) == wantWarning, msg .. ": warning " .. tostring(warning))
end
eq(S.DEFAULT_MULTIPLIER, 3, "default is 3")
parsed(nil, 3, false, "missing -> default, no warning")
parsed(3, 3, false, "plain")
parsed(2.5, 2.5, false, "decimal above 1")
parsed(0.5, 0.5, false, "decimal below 1 kept (shorter spray)")
parsed(1, 1, false, "vanilla")
parsed(250, 250, false, "no upper clamp")
parsed("2.5", 2.5, false, "numeric string")
parsed(0, math.huge, false, "zero -> infinite")
parsed(-1, math.huge, false, "negative -> infinite")
parsed("-0.5", math.huge, false, "negative string -> infinite")
parsed("abc", 3, true, "non-numeric string -> default + warning")
parsed(true, 3, true, "boolean -> default + warning")
parsed({}, 3, true, "table -> default + warning")
parsed(0/0, 3, true, "NaN -> default + warning")
local _, w1 = S.parseMultiplier("five")
assert(w1:find("five", 1, true), "warning names the bad value: " .. w1)

-- describe (load line text)
assert(S.describe(3) == "3x duration", S.describe(3))
assert(S.describe(0.5) == "0.5x duration", S.describe(0.5))
assert(S.describe(math.huge) == "infinite spray", S.describe(math.huge))

-- scaleSet
eq(S.scaleSet(90, 60, 3), 80, "drop scaled")
eq(S.scaleSet(60, 90, 3), 90, "rise untouched")
eq(S.scaleSet(50, 50, 3), 50, "no change")
eq(S.scaleSet(90, 60, 1), 60, "vanilla untouched")
eq(S.scaleSet(90, 60, math.huge), 90, "infinite keeps everything")
eq(S.scaleSet(90, 80, 0.5), 70, "0.5x doubles the drop")
eq(S.scaleSet(60, 90, 0.5), 90, "rise untouched at 0.5x")
eq(S.scaleSet(5, 2, 0.5), S.MIN_REMAINING, "faster drain stops just above 0 (game empties it)")
eq(S.scaleSet(0.0005, 0.0002, 0.5), 0.0002, "below the floor: leave the game's value")
eq(S.scaleSet(5, 0, 0.5), 0, "game already at 0: leave it")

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
eq(session.adjusted, 8, "adjustment total")
assert(not t:isActive("canA"), "inactive after stop")
assert(t:settle("canA", 100) == nil, "no write after stop")
w, session = t:stop("canA", 90)
assert(w == nil and session == nil, "stop without session")
local v = T.new(1)
v:start("c", 10)
assert(v:settle("c", 7) == nil, "vanilla multiplier never writes")
local inf = T.new(math.huge)
inf:start("c", 50)
eq(inf:settle("c", 49), 50, "infinite: drop fully restored")
eq(inf:settle("c", 48.5), 50, "infinite: stays at start")
local fast = T.new(0.5)
fast:start("c", 50)
eq(fast:settle("c", 49), 48, "0.5x: drop doubled")
local _, fs = fast:stop("c", nil)
eq(fs.adjusted, -1, "0.5x: negative adjustment")

-- ini
local Ini = require("ini")
local entries, problems = Ini.parse(table.concat({
  "\239\187\191; comment with a BOM before it",
  "# hash comment",
  "[Settings]",
  "DurationMultiplier = 2.5   ; inline comment",
  "probe=\"yes\"",
  "  debugLogs =  true  \r",
  "",
  "not a setting",
  "= 4",
  "durationMultiplier = 7",
}, "\n"))
assert(entries.durationmultiplier.value == "7", "last duplicate wins, keys case-insensitive")
assert(entries.durationmultiplier.line == 10, "line number of the kept entry")
assert(entries.probe.value == "yes", "quotes stripped")
assert(entries.debuglogs.value == "true", "whitespace and CR trimmed")
assert(#problems == 3, "malformed, empty key, duplicate: got " .. #problems)
assert(problems[1]:find("line 8", 1, true), problems[1])
entries, problems = Ini.parse("a = 1\r\nb = x # not a comment without space?\r\n")
assert(entries.a.value == "1", "CRLF file")
assert(entries.b.value == "x", "hash after whitespace starts a comment")
entries = Ini.parse("url = a#b")
assert(entries.url.value == "a#b", "hash without whitespace is part of the value")
entries, problems = Ini.parse("")
assert(next(entries) == nil and #problems == 0, "empty text")

-- config_store
local C = require("config_store")
local function loadText(text)
  local fh = assert(io.open([[$cfgPath]], "wb"))
  fh:write(text)
  fh:close()
  return C.load()
end
local function warned(cfg, needle)
  for _, w in ipairs(cfg.warnings) do
    if w:find(needle, 1, true) then return true end
  end
  return false
end

os.remove([[$cfgPath]])
local cfg = C.load()
assert(cfg.status == "created", "missing file -> created, got " .. cfg.status)
eq(cfg.durationMultiplier, 3, "created -> default")
assert(#cfg.warnings == 0, "creating is not a warning")
local fh = assert(io.open([[$cfgPath]], "rb"))
local created = fh:read("a")
fh:close()
assert(created:find("durationMultiplier = 3", 1, true), "default file has the setting")
assert(not created:find("debugLogs", 1, true) and not created:find("probe", 1, true), "dev keys not in the player file")
cfg = C.load()
assert(cfg.status == "loaded" and #cfg.warnings == 0, "created file reads back cleanly")
eq(cfg.durationMultiplier, 3, "created file -> 3")
assert(cfg.debugLogs == false and cfg.probe == false, "dev flags default off")

cfg = loadText("durationMultiplier = 5\ndebugLogs = true\nprobe = yes\n")
eq(cfg.durationMultiplier, 5, "config multiplier")
assert(cfg.debugLogs == true and cfg.probe == true, "dev flags on")
assert(#cfg.warnings == 0, "no warnings for a good config")

cfg = loadText("; nothing set\n")
eq(cfg.durationMultiplier, 3, "key not defined -> default")
assert(#cfg.warnings == 0, "missing key is not a warning")

cfg = loadText("durationMultiplier =\n")
eq(cfg.durationMultiplier, 3, "empty value -> default")
assert(#cfg.warnings == 0, "empty value is not a warning")

cfg = loadText("durationMultiplier = 0.25\n")
eq(cfg.durationMultiplier, 0.25, "decimal from file")

cfg = loadText("durationMultiplier = -3\n")
assert(cfg.durationMultiplier == math.huge, "negative from file -> infinite")

cfg = loadText("durationMultiplier = five\n")
eq(cfg.durationMultiplier, 3, "word -> default")
assert(#cfg.warnings == 1 and warned(cfg, "five"), "word warns, naming it")

cfg = loadText("durationMultipler = 5\n")
eq(cfg.durationMultiplier, 3, "typo key -> default")
assert(#cfg.warnings == 1 and warned(cfg, "durationMultipler"), "unknown key warns, naming it")

cfg = loadText("debugLogs = maybe\n")
assert(cfg.debugLogs == false and warned(cfg, "maybe"), "bad boolean -> off + warning")

cfg = loadText("durationMultiplier 5\n")
eq(cfg.durationMultiplier, 3, "malformed line -> default")
assert(warned(cfg, "line 1"), "malformed line warns with its line number")

-- A player setting that an existing file lacks is added; the rest stays as it was.
local function onDisk()
  local h = assert(io.open([[$cfgPath]], "rb"))
  local t = h:read("a")
  h:close()
  return t
end
local OLD = "; my notes\r\ndebugLogs = true\r\n"
cfg = loadText(OLD)
assert(table.concat(cfg.added or {}, ",") == "durationMultiplier", "missing setting is added")
assert(#cfg.warnings == 0 and cfg.debugLogs, "adding is not a warning, other values kept")
eq(cfg.durationMultiplier, 3, "added at its default")
local upgraded = onDisk()
assert(upgraded:sub(1, #OLD) == OLD, "existing text untouched")
assert(upgraded:find("\r\n\r\n; durationMultiplier:", 1, true), "added with its comment")
assert(upgraded:sub(-26) == "\r\ndurationMultiplier = 3\r\n", "setting line at the end")
assert(not upgraded:gsub("\r\n", ""):find("[\r\n]"), "one kind of line ending")
assert(not upgraded:find("probe", 1, true), "dev flag not added")
cfg = C.load()
assert(#cfg.added == 0 and #cfg.warnings == 0 and onDisk() == upgraded, "second load changes nothing")
loadText("durationMultiplier = 0.25\n")
assert(onDisk() == "durationMultiplier = 0.25\n", "complete file left alone")

cfg = loadText("")
assert(#cfg.added == 1 and #C.load().warnings == 0, "empty file gets the setting and reads back clean")
cfg = loadText("; durationMultiplier = 5\n")
assert(#cfg.added == 1, "a commented-out setting is missing")
cfg = loadText("durationMultiplier 5\n")
assert(#cfg.added == 0 and onDisk() == "durationMultiplier 5\n", "a setting on an unreadable line is not added")
cfg = loadText("DURATIONMULTIPLIER = 5")
assert(#cfg.added == 0 and onDisk() == "DURATIONMULTIPLIER = 5", "any letter case counts as present")
loadText("; mine\ndebugLogs = true")
assert(onDisk():find("; mine\ndebugLogs = true\n\n; durationMultiplier", 1, true) == 1, "no newline at the end, LF file")
local utf16 = "\255\254g\0r\0i\0p\0"
loadText(utf16)
assert(onDisk() == utf16, "UTF-16 file left alone")
-- Read-only file: defaults, no error, no warning.
local realOpen = io.open
io.open = function(path, mode)
  if mode == "ab" then return nil, "Permission denied" end
  return realOpen(path, mode)
end
cfg = loadText("debugLogs = true\n")
io.open = realOpen
assert(cfg.debugLogs and #cfg.added == 0 and #cfg.warnings == 0, "read-only file")

os.remove([[$cfgPath]])
print("PASS: scaling + spray_tracker + ini + config_store")
"@ | Set-Content -Path $testFile -Encoding ASCII

& $lua.Source $testFile
if ($LASTEXITCODE -ne 0) { throw "FAIL: Lua tests exited $LASTEXITCODE" }
