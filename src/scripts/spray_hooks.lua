--[[
  Native durability hooks that slow how fast the cleaning oil spray empties.

  Research (docs/design.md): the spray's remaining oil is its InventoryItem
  durability, drained by BP_OilSpray while in use. We pre-hook the native
  UInventoryItem durability setters and, for the spray's gameplay tag only,
  shrink any loss by config.durationMultiplier. Every other item passes through.

  Native (/Script/) hooks exist at startup in UE4SS 3.0.1 and support a pre
  callback plus a post callback; params are changed with RemoteUnrealParam:set().

  UNVERIFIED until the in-game probe runs:
    - which of the three functions the spray actually calls
    - the spray's exact gameplay tag (config.sprayTag)
    - whether a Change* call reaches SetDurability through the hooked path
      (the inChange depth guard below prevents double scaling if it does)
]]

local Log = require("log")
local Scaling = require("scaling")

local SprayHooks = {}

--- Native UFunction paths on UInventoryItem.
local FN_CHANGE = "/Script/IntoTheRadius.InventoryItem:ChangeDurability"
local FN_CHANGE_RATIO = "/Script/IntoTheRadius.InventoryItem:ChangeDurabilityByRatio"
local FN_SET = "/Script/IntoTheRadius.InventoryItem:SetDurability"

--- Active settings, captured in SprayHooks.install.
--- @type { durationMultiplier: number, sprayTag: string, probe: boolean }|nil
local settings = nil

--- Depth of Change* calls currently executing (guards SetDurability double scaling).
--- @type integer
local inChange = 0

--- Probe rate limiting: key -> { last: number, suppressed: integer }.
--- @type table<string, { last: number, suppressed: integer }>
local probeSeen = {}

--- Minimum seconds between probe lines for the same function+tag.
--- @type number
local PROBE_INTERVAL = 1.0

--- Read the gameplay tag string of an InventoryItem.
--- @param item any UInventoryItem UObject
--- @return string|nil tag such as "Item.Equipment.Cleaner.Spray", or nil on failure
local function itemTag(item)
    local ok, tag = pcall(function()
        return item.ItemId.TagName:ToString()
    end)
    if ok and type(tag) == "string" then
        return tag
    end
    return nil
end

--- Read an InventoryItem's current (absolute) durability.
--- @param item any UInventoryItem UObject
--- @return number|nil durability, or nil on failure
local function itemDurability(item)
    local ok, value = pcall(function()
        return item.Durability
    end)
    if ok and type(value) == "number" then
        return value
    end
    return nil
end

--- Unwrap the hook Context param to the InventoryItem UObject.
--- @param context any RemoteUnrealParam for self
--- @return any|nil item UObject, or nil when invalid
local function unwrapItem(context)
    local ok, item = pcall(function()
        return context:get()
    end)
    if ok and item ~= nil then
        return item
    end
    return nil
end

--- Probe mode: log a durability call, at most once per PROBE_INTERVAL per fn+tag.
--- Used during development to discover the spray's tag and drain path.
--- @param fnName string short function name
--- @param tag string|nil item gameplay tag
--- @param value number|nil the param value the game passed
--- @param current number|nil durability before the call
--- @return nil
local function probeLog(fnName, tag, value, current)
    local key = fnName .. "|" .. tostring(tag)
    local now = os.clock()
    local entry = probeSeen[key]
    if entry and (now - entry.last) < PROBE_INTERVAL then
        entry.suppressed = entry.suppressed + 1
        return
    end
    local suppressed = entry and entry.suppressed or 0
    probeSeen[key] = { last = now, suppressed = 0 }
    Log.always("probe %s tag=%s value=%s durability=%s (+%d similar)",
        fnName, tostring(tag), tostring(value), tostring(current), suppressed)
end

--- Whether an item is the cleaning oil spray.
--- @param tag string|nil item gameplay tag
--- @return boolean
local function isSpray(tag)
    return tag ~= nil and settings ~= nil and tag == settings.sprayTag
end

--- Shared pre-hook body for ChangeDurability / ChangeDurabilityByRatio.
--- Scales a negative first param for the spray; increments the inChange guard.
--- @param fnName string short function name for logs
--- @param context any RemoteUnrealParam for self
--- @param deltaParam any RemoteUnrealParam for the change amount
--- @return nil
local function onChangePre(fnName, context, deltaParam)
    inChange = inChange + 1
    local item = unwrapItem(context)
    if not item then
        return
    end
    local tag = itemTag(item)
    local okGet, delta = pcall(function()
        return deltaParam:get()
    end)
    if settings.probe then
        probeLog(fnName, tag, okGet and delta or nil, itemDurability(item))
    end
    if not okGet or type(delta) ~= "number" or not isSpray(tag) then
        return
    end
    local scaled = Scaling.scaleDelta(delta, settings.durationMultiplier)
    if scaled ~= delta then
        pcall(function()
            deltaParam:set(scaled)
        end)
    end
end

--- Shared post-hook body for Change* functions: release the inChange guard.
--- @return nil
local function onChangePost()
    if inChange > 0 then
        inChange = inChange - 1
    end
end

--- Pre-hook body for SetDurability: keep only 1/multiplier of a drop for the spray.
--- Skipped while inside a Change* call, which was already scaled.
--- @param context any RemoteUnrealParam for self
--- @param valueParam any RemoteUnrealParam for the new durability
--- @return nil
local function onSetPre(context, valueParam)
    local item = unwrapItem(context)
    if not item then
        return
    end
    local tag = itemTag(item)
    local current = itemDurability(item)
    local okGet, target = pcall(function()
        return valueParam:get()
    end)
    if settings.probe then
        probeLog("SetDurability", tag, okGet and target or nil, current)
    end
    if inChange > 0 or not okGet or type(target) ~= "number" or current == nil or not isSpray(tag) then
        return
    end
    local scaled = Scaling.scaleSet(current, target, settings.durationMultiplier)
    if scaled ~= target then
        pcall(function()
            valueParam:set(scaled)
        end)
    end
end

--- RegisterHook a native function with pre and post callbacks, logging failure.
--- @param path string full /Script/ UFunction path
--- @param pre function pre callback
--- @param post function|nil post callback
--- @return boolean registered
local function hook(path, pre, post)
    local ok, err = pcall(function()
        if post then
            RegisterHook(path, pre, post)
        else
            RegisterHook(path, pre)
        end
    end)
    if ok then
        Log.debug("hooked %s", path)
    else
        Log.always("could not hook %s: %s", path, tostring(err))
    end
    return ok
end

--- Install all durability hooks. Call once at startup.
--- @param cfg { durationMultiplier: number, sprayTag: string, probe: boolean } merged config
--- @return integer count of hooks registered (0-3)
function SprayHooks.install(cfg)
    settings = {
        durationMultiplier = cfg.durationMultiplier,
        sprayTag = cfg.sprayTag,
        probe = cfg.probe,
    }
    local count = 0
    if hook(FN_CHANGE, function(self, delta)
        onChangePre("ChangeDurability", self, delta)
    end, onChangePost) then
        count = count + 1
    end
    if hook(FN_CHANGE_RATIO, function(self, ratio)
        onChangePre("ChangeDurabilityByRatio", self, ratio)
    end, onChangePost) then
        count = count + 1
    end
    if hook(FN_SET, function(self, value)
        onSetPre(self, value)
    end) then
        count = count + 1
    end
    return count
end

return SprayHooks
