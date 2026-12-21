--[[
  Longer Oil Spray — Into the Radius 1 (UE4SS Lua)

  Entry point only: load config, install hooks, print the load line.
  Design: docs/design.md
]]

local VERSION = require("version")
local Log = require("log")
local ConfigStore = require("config_store")
local Scaling = require("scaling")
local SprayHooks = require("spray_hooks")

--- Merged player config (defaults + config.ini, created if missing).
local config = ConfigStore.load()

-- Gate debug logging before any further Log.debug calls. Config warnings
-- print regardless of debugLogs.
Log.setEnabled(config.debugLogs == true)
ConfigStore.logStatus(config)

-- Spray hooks attach later, when the first can exists (see spray_hooks.lua).
local watching = SprayHooks.install(config)

-- Always-on load confirmation (with config warnings, the only unconditional prints).
Log.always("Longer Oil Spray v%s loaded (%s%s)",
    VERSION, Scaling.describe(config.durationMultiplier), watching and "" or ", spray watcher FAILED")
