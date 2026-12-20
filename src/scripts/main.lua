--[[
  Longer Oil Spray — Into the Radius 1 (UE4SS Lua)

  Entry point only: load config, install hooks, print the load line.
  Design: docs/design.md
]]

local VERSION = require("version")
local Log = require("log")
local ConfigStore = require("config_store")
local SprayHooks = require("spray_hooks")

--- Merged player config (defaults + config.lua).
local config = ConfigStore.load()

-- Gate debug logging before any further Log.debug calls.
Log.setEnabled(config.debugLogs == true)
ConfigStore.logStatus(config)

-- Spray hooks attach later, when the first can exists (see spray_hooks.lua).
local watching = SprayHooks.install(config)

-- Always-on load confirmation (the only unconditional print in a normal session).
Log.always("Longer Oil Spray v%s loaded (%.2fx duration%s)",
    VERSION, config.durationMultiplier, watching and "" or ", spray watcher FAILED")
