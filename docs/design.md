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
| UE4SS native pre-hooks scaling durability loss for the spray tag | Tried in v0.1.0, failed: UE4SS 3.0.1 can't pass `ChangeDurability`'s out param `bSuccess` to Lua when a Blueprint calls it, so the hook callback never runs. Would also touch every item with the tag. |
| **UE4SS Blueprint hooks on the spray actor, refunding only the can being sprayed** | **Chosen (v0.2.0).** No assets, no conflicts, stacks with data mods, per-instance. |

## Approach

`src/scripts/spray_hooks.lua` hooks four functions on the spray actor class `BP_OilSpray_C` (post callbacks; Blueprint hooks have no pre callback):

- `OnUsed`: opens a session for **this can only**, keyed by the actor's address, with its current durability (`actor.inventoryItemRef.Durability`).
- `ReceiveTick`: for a can with an open session, compares durability to the last settled value and writes back so only `1/multiplier` of the drop is kept. Returns at once when no can is being sprayed.
- `OnEndUsed`: one last settle, then closes the session.
- `OnGripRelease`: the same, for a can dropped mid-spray (the game stops spraying, but `OnEndUsed` doesn't fire). Its params are not read.

Cans without a session are never written, even if they share the class or tag: a can is adjusted only between its own `OnUsed` and its `OnEndUsed` or `OnGripRelease`. Rises (refills) pass through. The session logic lives in `spray_tracker.lua` and the math in `scaling.lua`; both are pure and unit tested by `scripts/Test-Scaling.ps1`.

Blueprint UFunctions must be in memory before `RegisterHook`, so the hooks attach when the first `BP_OilSpray_C` object appears: `NotifyOnNewObject("/Script/IntoTheRadius.RadiusBaseItem")` checks each new item's class path, and a `FindFirstOf` at startup covers hot reload. The class path comes from the live object, not a guess.

Multiplier (`scaling.lua`, v0.3.0): any positive number n keeps 1/n of each drop, so n < 1 drains faster. 0 or negative means infinite (stored as `math.huge`; drops are fully restored). Missing means 3; non-numeric (including an unquoted word, which the config sandbox reads as its own name) means 3 plus an always-on warning. Faster drain never writes below `MIN_REMAINING` (0.001), so the game's own next drain takes the can to 0 and runs its normal empty-can handling.

Durability is written straight to the `UInventoryItem.Durability` field. `SetDurability` is avoided because it has the same `bSuccess` out param.

## Probe results

### 2026-12-20, v0.1.0 (native setter hooks)

- The mod loaded with 3/3 hooks, but every `ChangeDurability` call failed inside UE4SS before reaching Lua: `[push_boolproperty] data pointer is nullptr` on `bSuccess` (561 times in one session). No probe lines, no scaling. `ChangeDurabilityByRatio` and `SetDurability` logged nothing.
- `ChangeDurability` was called in ~10/s bursts; one ~6 s burst lined up with a ~5 s spray, so it is very likely the spray's drain path (not confirmed: the item couldn't be read). Other bursts ran at 20 to 70/s, so other items drain through it too.
- Vanilla drain: about 20% of a fresh can in ~5 s of spraying.

### 2026-12-20, v0.2.0 (spray actor hooks) — passed

- Hooks attached at load (a can was already in the level): `/Game/ITR/BPs/Misc/Cleaning/BP_OilSpray.BP_OilSpray_C` `OnUsed`, `OnEndUsed`, `ReceiveTick`, 3/3. No hook errors.
- Two fresh cans, each sprayed ~4 s, got separate sessions (different actor keys): 100 → 92.59 (refunded 14.83, 278 ticks) and 100 → 92.48 (refunded 15.04, 282 ticks). Vanilla drop would have been ~22.4, so the kept drop is exactly 1/3 at 3x.
- `OnUsed` / `OnEndUsed` fire once per press and release. The direct `Durability` write sticks, and the bar went down smoothly (user check).
- Tag `Item.Equipment.Cleaner.Spray`. `Durability` is absolute, 0 to 100 for a fresh can.

### 2026-12-20, v0.2.0, can dropped mid-spray — failed

- `probe start` with no `probe end`: dropping a can while spraying skips `OnEndUsed`, so the session stayed open. The can stopped spraying when dropped (user check). Fixed in v0.2.1 by also ending the session on `OnGripRelease` (chosen over an idle timeout so nothing is adjusted after the can leaves the hand).

### 2026-12-20, v0.2.1, grip cases — passed

4/4 hooks attached, no hook errors. One can, four sessions, each refunded exactly 2/3 of its drop and nothing after it ended:

| Case | Ended by |
| --- | --- |
| Dropped while spraying | `OnGripRelease` |
| Sprayed, stopped, then dropped | `OnEndUsed` (the later `OnGripRelease` found no session, no-op) |
| Other hand grabbed while spraying (spray stops), first hand released | `OnGripRelease` |
| Passed to the other hand while spraying, both kept gripped | `OnGripRelease` at the hand-off; the spray stops there too (user check), so no `bIsHeld` check is needed |

### 2026-12-20, v0.3.0, multiplier modes — passed

- `0.1`: two fresh cans went 100 → 0 in 125 ticks each; the game emptied them from the 0.001 floor and handled them like vanilla empty cans (user check).
- `0` (infinite): a can stayed at 100.0000 through 304 ticks of spraying.
- `five` (bare word): always-on `WARNING: durationMultiplier = "five" is not a number; using the default 3x duration`, then 3x behavior.

### 2026-12-20, v0.4.0, config.ini first run — passed

- `Deploy.ps1 -FreshConfig`, then a mod restart: the mod wrote `config.ini` (default text, 558 bytes) and loaded at `3x duration` with no warnings.
- Edited in Notepad to `durationMultiplier = 0` plus a misspelled `durationMultipler = 5` line: `WARNING: config.ini line 14: unknown setting "durationMultipler" (ignored; check the spelling)`, then `infinite spray`, and the bar didn't move while spraying (user check).

### 2026-12-30, v1.0.1, missing setting added back — passed

- Deleted the `durationMultiplier` line from an existing `config.ini` and started the game: the setting was appended with its comment at `3`, and every other line was unchanged (file compared with a backup; user check).

## Open questions

None open. Re-run the drop test on each version that touches session handling.

### Probe procedure

`dev/config.ini` (copied by `Deploy.ps1`) has `debugLogs = true` and `probe = true`. Deploy, load a save, spray one can for about 5 seconds, then read `UE4SS.log`. Look for `[LongerOilSpray] hooked .../BP_OilSpray_C:...` lines and a `probe start` / `probe end` pair per spray: they give the can, tag, durability before and after, refund total, tick count and write count.

## Packaging

Zip: `README.md` + `LongerOilSpray/{enabled.txt, Scripts/*.lua}`. No config file is shipped (`Package.ps1` fails if one sneaks in).

## Config file (v0.4.0)

`config.ini`, flat `key = value`, chosen over Lua (one typo breaks the whole file, looks like code) and JSON (no comments, strict syntax, no parser in UE4SS 3.0.1). `ini.lua` is a small forgiving parser: `;`/`#` comments, inline comments after whitespace, BOM, CRLF, quotes, case-insensitive keys; a bad line is skipped and reported, never affecting other lines.

The mod writes `config.ini` with the commented defaults when it's missing. Because the file isn't in the zip, Vortex or manual updates leave the player's value alone. A player setting that an existing file lacks is appended with its comment at its default (v1.0.1); nothing the player wrote is changed, and a file saved as UTF-16 or read-only is left as it is. Unknown setting names and unreadable lines get the same always-on warning as unusable values. `debugLogs` and `probe` are read if present but are not in the generated file.
