# Longer Oil Spray — design

## Goal

Make the cleaning oil spray (ITR1 2.7) last longer, affecting **only that item**, with the broadest possible compatibility.

## Research summary (2026-12-20)

### Existing mods

- **Aeyos' Quality of Life** (Nexus intotheradiusvr 235, Dec 2023): 5x spray duration, bundled with a Lydia artifact change in one pak. Overrides `DT_ItemInfos`, so it conflicts with any other mod that edits that table.
- **PENETRATOR Overhaul** (473): lowers spray durability and doubles spawns. Large overhaul with dependencies.
- No standalone, minimal spray-duration mod exists.

### How the spray empties

- Aeyos changed duration through `DT_ItemInfos`, so remaining oil is the item's **durability** (`FPRItemInfo.ItemParameters.Durability` sets the max; `DestroyedAtZeroDurability` removes empty cans).
- `ABP_OilSpray_C` (types dump) has `OnUsed`, `OnEndUsed`, `ReceiveTick` and no tunable rate fields (unlike `BP_Cleaner_Rod`, which exposes `TissueDurabilityUsePercentPerTick`). The drain rate is a literal inside the Blueprint.
- Native setters on `UInventoryItem` (`/Script/IntoTheRadius`): `ChangeDurability(float, EDamageCategory, out bool, out float)`, `ChangeDurabilityByRatio(float, ...)`, `SetDurability(float, out bool)`. `UInventoryItem.ItemId` is the item's `FGameplayTag`; `Durability` is the current value.

### Options considered

| Option | Verdict |
| --- | --- |
| Pak overriding `DT_ItemInfos` | Rejected: whole-table override conflicts with every item-data mod. |
| ITR Patch Utility (Nexus 408) line patch | Rejected for now: early development, untested on `DT_ItemInfos`, index-addressed rows, extra tool for every user. |
| UE4SS `UDataTable` Lua API to edit the row at runtime | Not available in the UE4SS 3.0.1 build ITR players use (dev/experimental API only). |
| **UE4SS native pre-hooks scaling durability loss for the spray tag** | **Chosen.** No assets, no conflicts, stacks with data mods. |

## Approach

`src/scripts/spray_hooks.lua` registers pre-hooks (and post-hooks where needed) on the three native setters. For items whose `ItemId` tag equals `config.sprayTag`:

- `ChangeDurability` / `ChangeDurabilityByRatio`: a negative amount is divided by `durationMultiplier` via `RemoteUnrealParam:set()`.
- `SetDurability`: if the new value is lower than the current value, only `1/multiplier` of the drop is kept.
- A depth guard skips `SetDurability` while a `Change*` call is running, to avoid double scaling if one calls the other through a hooked path.

All other items pass through untouched. The math lives in `scaling.lua` (pure, unit tested by `scripts/Test-Scaling.ps1`).

## Open questions (resolve with the in-game probe)

1. Which native function the spray's drain uses, if any. If none fires while spraying, the drain is pure Blueprint (for example writing `Durability` directly) and we need a different hook (see fallback).
2. The spray's exact gameplay tag. `Item.Equipment.Cleaner.Spray` is a guess from `BP_Proxy_Item_Equipment_Cleaner_Spray`.
3. Whether `Durability` is absolute or a ratio (affects nothing in the math, but matters for logs and the fallback).
4. Whether `RemoteUnrealParam:set()` in a native pre-hook changes the value the function receives in UE4SS 3.0.1-141.
5. Performance: `ChangeDurability` fires for all items (gun wear, hourly decay). The tag check should be cheap; measure if needed.

### Probe procedure

`config.lua` in the repo has `debugLogs = true` and `probe = true`. Deploy, load a save, hold a can and spray for a few seconds, then read `UE4SS.log`. Look for `[LongerOilSpray] probe ...` lines while spraying: they give the function name, tag, value and current durability. Then set `probe = false`.

### Fallback if no native setter fires

Hook `BP_OilSpray_C:ReceiveTick` (post callback; Blueprint hooks have no pre callback). Track each spray's durability between ticks and refund `(1 - 1/multiplier)` of any drop by writing back through `SetDurability`. Blueprint UFunctions must already be in memory before `RegisterHook`, so register after the class loads (LootMap's `tryRegisterHook` pattern), and find the asset path from a live instance rather than guessing.

## Packaging

Same zip shape as LootMap: `README.md` + `LongerOilSpray/{enabled.txt, config.lua, Scripts/*.lua}`. The packaged `config.lua` forces `debugLogs = false` and `probe = false`.
