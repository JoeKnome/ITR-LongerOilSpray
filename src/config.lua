--[[
  Longer Oil Spray player config.

  Deployed next to the mod as:  <LuaMods>/LongerOilSpray/config.lua
  Restart the game (or UE4SS mods) after editing.
]]

return {
    -- How many times longer a can of cleaning oil spray lasts.
    -- 1 = vanilla, 2 = twice as long, 3 = three times as long. Range 1–100.
    durationMultiplier = 3.0,

    -- Gameplay tag of the cleaning oil spray item. Only this item is affected.
    -- Leave as is unless a game update renames the item.
    sprayTag = "Item.Equipment.Cleaner.Spray",

    -- Verbose UE4SS console logging. Packaged builds ship false.
    debugLogs = true,

    -- Development only: log every item durability change (rate-limited) to
    -- confirm the spray's tag and drain path. Packaged builds ship false.
    probe = true,
}
