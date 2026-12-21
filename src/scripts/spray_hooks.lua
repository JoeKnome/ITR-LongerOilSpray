--[[
  Blueprint hooks that slow how fast the cleaning oil spray empties.

  Why not the native durability setters: UE4SS 3.0.1 cannot pass
  UInventoryItem:ChangeDurability's out param bSuccess to a Lua hook when a
  Blueprint calls it ("[push_boolproperty] data pointer is nullptr"), so the
  callback never runs (probe of 2026-12-20, docs/design.md).

  Instead we hook the spray actor class BP_OilSpray_C:
    OnUsed      -> start a session for THIS can (keyed by actor identity)
    ReceiveTick -> for a can with a session, rewrite durability so only
                   1/multiplier of each drop since the last tick is kept
                   (less above 1, more below 1, none when infinite)
    OnEndUsed   -> final settle, end the session (trigger released)
    OnGripRelease -> same, for a can dropped mid-spray (OnEndUsed doesn't fire)
  Only the can whose own OnUsed fired is adjusted. Other cans, even of the same
  class or tag, are never written.

  Blueprint hooks need the UFunction in memory, so they are registered once the
  first BP_OilSpray_C object exists (NotifyOnNewObject on the native item base,
  or FindFirstOf at startup for hot reload). Blueprint hooks have no pre
  callback; all callbacks here run after the function.
]]

local Log = require("log")
local SprayTracker = require("spray_tracker")

local SprayHooks = {}

--- Blueprint class name of the cleaning oil spray actor.
--- @type string
local SPRAY_CLASS = "BP_OilSpray_C"

--- Native base class of world items, used to spot the first spray object.
--- @type string
local BASE_ITEM_CLASS = "/Script/IntoTheRadius.RadiusBaseItem"

--- Spray functions we hook, in registration order.
--- @type string[]
local HOOKED_FUNCTIONS = { "OnUsed", "OnEndUsed", "OnGripRelease", "ReceiveTick" }

--- Active settings, captured in SprayHooks.install.
--- @type { durationMultiplier: number, probe: boolean }|nil
local settings = nil

--- Per-can session state (pure module).
--- @type SprayTracker|nil
local tracker = nil

--- Number of cans with an open session (lets ReceiveTick return early).
--- @type integer
local activeCount = 0

--- Per-session tick and write counters for probe logs, keyed like the tracker.
--- @type table<any, { ticks: integer, writes: integer }>
local stats = {}

--- True once the spray hooks are registered (or registration was attempted).
--- @type boolean
local attached = false

--- True while an attach is queued, so spawn bursts don't queue many.
--- @type boolean
local attachQueued = false

--- Log a probe line (only when config.probe is on).
--- @param fmt string string.format pattern
--- @param ... any format arguments
--- @return nil
local function probeLog(fmt, ...)
    if settings and settings.probe then
        Log.always("probe " .. fmt, ...)
    end
end

--- Whether a value is a live UObject.
--- @param obj any value to check
--- @return boolean
local function isValid(obj)
    if type(obj) ~= "userdata" then
        return false
    end
    local ok, valid = pcall(function()
        return obj:IsValid()
    end)
    return ok and valid == true
end

--- Unwrap a hook's Context param to the spray actor.
--- @param context any RemoteUnrealParam for self
--- @return any|nil actor UObject, or nil when invalid
local function unwrapActor(context)
    local ok, actor = pcall(function()
        return context:get()
    end)
    if ok and isValid(actor) then
        return actor
    end
    return nil
end

--- Stable identity of one can actor for the lifetime of the actor.
--- Uses the object address; falls back to the full object name.
--- @param actor any spray actor UObject
--- @return any|nil key, or nil when neither is readable
local function canKey(actor)
    local ok, addr = pcall(function()
        return actor:GetAddress()
    end)
    if ok and addr ~= nil then
        return addr
    end
    local okName, name = pcall(function()
        return actor:GetFullName()
    end)
    if okName and type(name) == "string" then
        return name
    end
    return nil
end

--- The InventoryItem behind a spray actor (its durability is the oil left).
--- @param actor any spray actor UObject
--- @return any|nil UInventoryItem, or nil when unavailable
local function canItem(actor)
    local ok, item = pcall(function()
        return actor.inventoryItemRef
    end)
    if ok and isValid(item) then
        return item
    end
    return nil
end

--- Read an InventoryItem's current durability.
--- @param item any UInventoryItem UObject
--- @return number|nil durability, or nil on failure
local function readDurability(item)
    local ok, value = pcall(function()
        return item.Durability
    end)
    if ok and type(value) == "number" then
        return value
    end
    return nil
end

--- Write an InventoryItem's durability field directly.
--- @param item any UInventoryItem UObject
--- @param value number new durability
--- @return boolean written
local function writeDurability(item, value)
    local ok = pcall(function()
        item.Durability = value
    end)
    return ok
end

--- Read an InventoryItem's gameplay tag (probe logs only).
--- @param item any UInventoryItem UObject
--- @return string tag, or "?" when unreadable
local function itemTag(item)
    local ok, tag = pcall(function()
        return item.ItemId.TagName:ToString()
    end)
    if ok and type(tag) == "string" then
        return tag
    end
    return "?"
end

--- Settle one can against its session and write back if a drop was scaled.
--- @param key any can identity
--- @param item any UInventoryItem of that can
--- @return nil
local function settleCan(key, item)
    local current = readDurability(item)
    local write = tracker:settle(key, current)
    if write ~= nil and writeDurability(item, write) then
        local s = stats[key]
        if s then
            s.writes = s.writes + 1
        end
    end
end

--- OnUsed post-hook: open a session for this can only.
--- @param context any RemoteUnrealParam for the spray actor
--- @return nil
local function onUsed(context)
    local actor = unwrapActor(context)
    if not actor then
        return
    end
    local key = canKey(actor)
    local item = canItem(actor)
    local durability = item and readDurability(item)
    if key == nil or durability == nil then
        Log.debug("OnUsed: could not read can (key=%s, durability=%s)", tostring(key), tostring(durability))
        return
    end
    if not tracker:isActive(key) then
        activeCount = activeCount + 1
    end
    tracker:start(key, durability)
    stats[key] = { ticks = 0, writes = 0 }
    probeLog("start can=%s tag=%s durability=%.4f", tostring(key), itemTag(item), durability)
end

--- Final settle and close this can's session. Shared by OnEndUsed and
--- OnGripRelease (dropping a can mid-spray skips OnEndUsed).
--- @param context any RemoteUnrealParam for the spray actor
--- @param reason string what ended the session, for probe logs
--- @return nil
local function endSession(context, reason)
    local actor = unwrapActor(context)
    if not actor then
        return
    end
    local key = canKey(actor)
    if key == nil or not tracker:isActive(key) then
        return
    end
    local item = canItem(actor)
    if item then
        settleCan(key, item)
    end
    local _, session = tracker:stop(key, nil)
    activeCount = math.max(0, activeCount - 1)
    local s = stats[key] or { ticks = 0, writes = 0 }
    stats[key] = nil
    if session then
        local final = item and readDurability(item)
        probeLog("end (%s) can=%s durability %.4f -> %s, adjusted %+.4f (%d ticks, %d writes)",
            reason, tostring(key), session.start, final and string.format("%.4f", final) or "?",
            session.adjusted, s.ticks, s.writes)
    end
end

--- OnEndUsed post-hook: the trigger was released.
--- @param context any RemoteUnrealParam for the spray actor
--- @return nil
local function onEndUsed(context)
    endSession(context, "OnEndUsed")
end

--- OnGripRelease post-hook: the can left the hand (the game stops spraying).
--- Its params (controller, grip struct, bWasSocketed) are not read.
--- @param context any RemoteUnrealParam for the spray actor
--- @return nil
local function onGripRelease(context)
    endSession(context, "OnGripRelease")
end

--- ReceiveTick post-hook: settle a can that is being sprayed. Cheap no-op otherwise.
--- @param context any RemoteUnrealParam for the spray actor
--- @return nil
local function onTick(context)
    if activeCount == 0 then
        return
    end
    local actor = unwrapActor(context)
    if not actor then
        return
    end
    local key = canKey(actor)
    if key == nil or not tracker:isActive(key) then
        return
    end
    local s = stats[key]
    if s then
        s.ticks = s.ticks + 1
    end
    local item = canItem(actor)
    if item then
        settleCan(key, item)
    end
end

--- Callbacks by hooked function name.
--- @type table<string, fun(context: any)>
local CALLBACKS = {
    OnUsed = onUsed,
    OnEndUsed = onEndUsed,
    OnGripRelease = onGripRelease,
    ReceiveTick = onTick,
}

--- The "/Game/..." class path of a live object's class.
--- @param obj any UObject
--- @return string|nil class path, or nil when unreadable
local function classPathOf(obj)
    local ok, full = pcall(function()
        return obj:GetClass():GetFullName()
    end)
    if not ok or type(full) ~= "string" then
        return nil
    end
    return string.match(full, "%s(/.+)$")
end

--- Whether a class path names the spray class exactly (not a lookalike).
--- @param path string|nil class path from classPathOf
--- @return boolean
local function isSprayClassPath(path)
    return path ~= nil and string.sub(path, -(#SPRAY_CLASS + 1)) == "." .. SPRAY_CLASS
end

--- Register the spray hooks on a class path. Runs once.
--- @param classPath string e.g. "/Game/.../BP_OilSpray.BP_OilSpray_C"
--- @return nil
local function attach(classPath)
    if attached then
        return
    end
    attached = true
    local count = 0
    for _, fn in ipairs(HOOKED_FUNCTIONS) do
        local path = classPath .. ":" .. fn
        local callback = CALLBACKS[fn]
        local ok, err = pcall(function()
            RegisterHook(path, function(context)
                callback(context)
            end)
        end)
        if ok then
            count = count + 1
            Log.debug("hooked %s", path)
        else
            Log.always("could not hook %s: %s", path, tostring(err))
        end
    end
    Log.debug("spray hooks attached (%d/%d) on %s", count, #HOOKED_FUNCTIONS, classPath)
end

--- Queue attach on the game thread (outside the object-construction callback).
--- @param classPath string spray class path
--- @return nil
local function queueAttach(classPath)
    if attached or attachQueued then
        return
    end
    attachQueued = true
    ExecuteWithDelay(0, function()
        ExecuteInGameThread(function()
            attachQueued = false
            attach(classPath)
        end)
    end)
end

--- Try to find an existing spray (hot reload, or a can already in the level).
--- @return nil
local function attachFromExisting()
    ExecuteInGameThread(function()
        if attached then
            return
        end
        local ok, spray = pcall(FindFirstOf, SPRAY_CLASS)
        if ok and isValid(spray) then
            local path = classPathOf(spray)
            if isSprayClassPath(path) then
                attach(path)
            end
        end
    end)
end

--- Install the spray tracking. Call once at startup. Hooks attach later, when
--- the first spray object exists.
--- @param cfg { durationMultiplier: number, probe: boolean } merged config
--- @return boolean watching true if the spawn watcher is registered
function SprayHooks.install(cfg)
    settings = {
        durationMultiplier = cfg.durationMultiplier,
        probe = cfg.probe,
    }
    tracker = SprayTracker.new(cfg.durationMultiplier)

    local ok, err = pcall(function()
        NotifyOnNewObject(BASE_ITEM_CLASS, function(obj)
            if attached or attachQueued then
                return
            end
            local path = classPathOf(obj)
            if isSprayClassPath(path) then
                queueAttach(path)
            end
        end)
    end)
    if not ok then
        Log.always("could not watch for spray cans: %s", tostring(err))
    end
    attachFromExisting()
    return ok
end

--- Whether the spray hooks have been registered.
--- @return boolean
function SprayHooks.isAttached()
    return attached
end

return SprayHooks
