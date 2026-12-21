--[[
  Pure durability-scaling math and multiplier parsing. No UE4SS calls, so it
  can be unit tested with plain Lua (scripts/Test-Scaling.ps1).

  A multiplier of N means a can lasts N times as long: every loss is divided by N.
    N > 1      lasts longer (default 3)
    N = 1      vanilla
    0 < N < 1  lasts shorter (losses grow)
    N <= 0     infinite (stored as math.huge: losses are fully restored)
  Gains (refills, repairs) are never scaled.
]]

local Scaling = {}

--- Multiplier used when the config doesn't set one, or sets an unusable one.
--- @type number
Scaling.DEFAULT_MULTIPLIER = 3.0

--- Multiplier value that means "infinite spray".
--- @type number
Scaling.INFINITE = math.huge

--- When faster drain would take a can to 0 or below, it is left at this much
--- instead, so the game's own next drain empties it through its normal path
--- (which handles removing empty cans).
--- @type number
Scaling.MIN_REMAINING = 0.001

--- Turn a raw config value into a multiplier.
--- nil (not set) gives the default silently. Numbers and numeric strings are
--- used as is, except 0 and negatives, which mean infinite. Anything else
--- (words, booleans, tables, NaN) gives the default plus a warning message.
--- @param value any raw config value
--- @return number multiplier (> 0, possibly Scaling.INFINITE)
--- @return string|nil warning message for the player, or nil when the value is fine
function Scaling.parseMultiplier(value)
    if value == nil then
        return Scaling.DEFAULT_MULTIPLIER, nil
    end
    local n = nil
    if type(value) == "number" or type(value) == "string" then
        n = tonumber(value)
    end
    if n == nil or n ~= n then
        local shown = type(value) == "string" and string.format("%q", value) or tostring(value)
        return Scaling.DEFAULT_MULTIPLIER, string.format(
            "durationMultiplier = %s is not a number; using the default %s",
            shown, Scaling.describe(Scaling.DEFAULT_MULTIPLIER))
    end
    if n <= 0 then
        return Scaling.INFINITE, nil
    end
    return n, nil
end

--- Whether a multiplier means infinite spray.
--- @param multiplier number parsed multiplier
--- @return boolean
function Scaling.isInfinite(multiplier)
    return multiplier == Scaling.INFINITE
end

--- Short player-facing description of a multiplier, for the load line.
--- @param multiplier number parsed multiplier
--- @return string e.g. "3x duration", "0.5x duration" or "infinite spray"
function Scaling.describe(multiplier)
    if Scaling.isInfinite(multiplier) then
        return "infinite spray"
    end
    return string.format("%gx duration", multiplier)
end

--- Scale an absolute durability change from one observed value to the next.
--- A drop is divided by the multiplier: smaller above 1, larger below 1, gone
--- when infinite. Rises pass through. A faster drain never goes below
--- MIN_REMAINING, and never below a value the game already set.
--- @param current number durability before the change
--- @param target number durability the game moved to
--- @param multiplier number parsed multiplier (> 0, possibly INFINITE)
--- @return number adjusted value to set
function Scaling.scaleSet(current, target, multiplier)
    if target >= current or multiplier == 1 then
        return target
    end
    if Scaling.isInfinite(multiplier) then
        return current
    end
    local result = current - (current - target) / multiplier
    if result < target and result < Scaling.MIN_REMAINING then
        return math.min(target, Scaling.MIN_REMAINING)
    end
    return result
end

return Scaling
