--[[
  Load the player's config.lua and merge it over hard defaults.
  Missing keys, a missing file, or a parse error all fall back to defaults.
]]

local Paths = require("paths")
local Log = require("log")
local Scaling = require("scaling")

local ConfigStore = {}

--- Built-in defaults when config.lua is missing or incomplete.
--- debugLogs and probe default to false for end users; the dev config.lua sets them true.
local HARD_DEFAULTS = {
    durationMultiplier = 3.0,
    sprayTag = "Item.Equipment.Cleaner.Spray",
    debugLogs = false,
    probe = false,
}

--- Load a Lua file that returns a table.
--- @param path string filesystem path
--- @return table|nil data parsed table, or nil when missing/invalid
--- @return boolean existed true when the file could be opened
local function readLuaTable(path)
    local f = io.open(path, "r")
    if not f then
        return nil, false
    end
    local body = f:read("*a")
    f:close()
    if body == nil or body == "" then
        return nil, true
    end
    local chunk = load(body, "@" .. path, "t", {})
    if not chunk then
        return nil, true
    end
    local ok, data = pcall(chunk)
    if ok and type(data) == "table" then
        return data, true
    end
    return nil, true
end

--- Load and merge config from disk; always returns a complete config table.
--- Does not enable logging itself; main.lua calls Log.setEnabled(cfg.debugLogs).
--- @return { durationMultiplier: number, sprayTag: string, debugLogs: boolean, probe: boolean, configPath: string, status: "loaded"|"missing"|"invalid" }
function ConfigStore.load()
    local cfg = {
        durationMultiplier = HARD_DEFAULTS.durationMultiplier,
        sprayTag = HARD_DEFAULTS.sprayTag,
        debugLogs = HARD_DEFAULTS.debugLogs,
        probe = HARD_DEFAULTS.probe,
        configPath = Paths.configFile(),
        status = "missing",
    }

    local data, existed = readLuaTable(cfg.configPath)
    if data then
        cfg.status = "loaded"
        if data.durationMultiplier ~= nil then
            cfg.durationMultiplier = data.durationMultiplier
        end
        if type(data.sprayTag) == "string" and data.sprayTag ~= "" then
            cfg.sprayTag = data.sprayTag
        end
        if data.debugLogs ~= nil then
            cfg.debugLogs = data.debugLogs and true or false
        end
        if data.probe ~= nil then
            cfg.probe = data.probe and true or false
        end
    elseif existed then
        cfg.status = "invalid"
    end

    cfg.durationMultiplier = Scaling.sanitizeMultiplier(cfg.durationMultiplier)
    return cfg
end

--- Emit deferred config-load debug lines (call after Log.setEnabled).
--- @param cfg table result of ConfigStore.load
--- @return nil
function ConfigStore.logStatus(cfg)
    Log.debug("config %s: %s", cfg.status, tostring(cfg.configPath))
    Log.debug("durationMultiplier=%.2f sprayTag=%s probe=%s",
        cfg.durationMultiplier, cfg.sprayTag, tostring(cfg.probe))
end

return ConfigStore
