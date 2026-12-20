--[[
  Longer Oil Spray player config.

  Deployed next to the mod as:  <LuaMods>/LongerOilSpray/config.lua
  Restart the game (or UE4SS mods) after editing.
]]

return {
    -- How many times longer a can of cleaning oil spray lasts.
    -- 1 = vanilla, 2 = twice as long, 3 = three times as long. Range 1–100.
    durationMultiplier = 3.0,

    -- Verbose UE4SS console logging. Packaged builds ship false.
    debugLogs = true,

    -- Development only: log each spray session (start, drain, refund, tag) to
    -- confirm the hooks work. Packaged builds ship false.
    probe = true,
}
