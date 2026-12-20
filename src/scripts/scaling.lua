--[[
  Pure durability-scaling math. No UE4SS calls, so it can be unit tested with
  plain Lua (scripts/Test-Scaling.ps1).

  A multiplier of N means a can lasts N times as long: every loss is divided by N.
  Gains (refills, repairs) are never scaled.
]]

local Scaling = {}

--- Smallest multiplier accepted from config; anything lower is treated as vanilla.
--- @type number
Scaling.MIN_MULTIPLIER = 1.0

--- Largest multiplier accepted from config (keeps typos like 1000 sane).
--- @type number
Scaling.MAX_MULTIPLIER = 100.0

--- Clamp a config value to a usable multiplier.
--- Non-numbers and values below MIN_MULTIPLIER become 1 (vanilla).
--- @param value any raw config value
--- @return number multiplier in [MIN_MULTIPLIER, MAX_MULTIPLIER]
function Scaling.sanitizeMultiplier(value)
    local n = tonumber(value)
    if n == nil or n ~= n or n < Scaling.MIN_MULTIPLIER then
        return Scaling.MIN_MULTIPLIER
    end
    if n > Scaling.MAX_MULTIPLIER then
        return Scaling.MAX_MULTIPLIER
    end
    return n
end

--- Scale a relative durability change (ChangeDurability / ChangeDurabilityByRatio).
--- Negative deltas (losses) shrink by the multiplier; zero and positive pass through.
--- @param delta number requested change
--- @param multiplier number sanitized multiplier (>= 1)
--- @return number adjusted change
function Scaling.scaleDelta(delta, multiplier)
    if delta >= 0 or multiplier <= 1 then
        return delta
    end
    return delta / multiplier
end

--- Scale an absolute durability assignment (SetDurability).
--- If the new value is lower than the current one, only 1/multiplier of the drop is kept.
--- @param current number durability before the call
--- @param target number value the game wants to set
--- @param multiplier number sanitized multiplier (>= 1)
--- @return number adjusted value to set
function Scaling.scaleSet(current, target, multiplier)
    if target >= current or multiplier <= 1 then
        return target
    end
    return current - (current - target) / multiplier
end

return Scaling
