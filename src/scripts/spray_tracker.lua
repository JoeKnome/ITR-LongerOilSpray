--[[
  Per-can spray session state. Pure Lua (no UE4SS calls), unit tested by
  scripts/Test-Scaling.ps1.

  A session exists only for a can that is being sprayed right now: it starts on
  that can's OnUsed and ends on its OnEndUsed (or when it leaves the hand). Each
  session remembers the can's last settled durability. Any drop seen since then
  is divided by the multiplier (shrunk above 1, grown below 1, removed when
  infinite); rises (refills) pass through. Cans without a session are never
  touched, whatever their type or tag.
]]

local Scaling = require("scaling")

--- @class SpraySession
--- @field start number durability when spraying began
--- @field last number durability after the last settle (what we wrote or saw)
--- @field adjusted number total durability added back this session (negative when the spray drains faster)

--- @class SprayTracker
--- @field multiplier number parsed duration multiplier (> 0, math.huge = infinite)
--- @field sessions table<any, SpraySession> active sessions keyed by can identity
local SprayTracker = {}
SprayTracker.__index = SprayTracker

--- Create a tracker with no active sessions.
--- @param multiplier number parsed duration multiplier (> 0, math.huge = infinite)
--- @return SprayTracker
function SprayTracker.new(multiplier)
    return setmetatable({ multiplier = multiplier, sessions = {} }, SprayTracker)
end

--- Start (or restart) the spray session for one can.
--- @param key any identity of the can actor (address or full name)
--- @param durability number the can's current durability
--- @return nil
function SprayTracker:start(key, durability)
    self.sessions[key] = { start = durability, last = durability, adjusted = 0 }
end

--- Whether a can currently has a spray session.
--- @param key any identity of the can actor
--- @return boolean
function SprayTracker:isActive(key)
    return self.sessions[key] ~= nil
end

--- Settle a can's durability against its session: keep 1/multiplier of any
--- drop since the last settle.
--- @param key any identity of the can actor
--- @param durability number the can's current durability
--- @return number|nil value to write back, or nil when no write is needed (no session, no drop, vanilla)
function SprayTracker:settle(key, durability)
    local session = self.sessions[key]
    if session == nil or type(durability) ~= "number" then
        return nil
    end
    local target = Scaling.scaleSet(session.last, durability, self.multiplier)
    session.last = target
    if target ~= durability then
        session.adjusted = session.adjusted + (target - durability)
        return target
    end
    return nil
end

--- Settle one last time and end the can's session.
--- @param key any identity of the can actor
--- @param durability number|nil the can's current durability (nil skips the final settle)
--- @return number|nil value to write back, or nil when no write is needed
--- @return SpraySession|nil the ended session, or nil when there was none
function SprayTracker:stop(key, durability)
    local write = nil
    if durability ~= nil then
        write = self:settle(key, durability)
    end
    local session = self.sessions[key]
    self.sessions[key] = nil
    return write, session
end

return SprayTracker
