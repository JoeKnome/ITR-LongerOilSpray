# Longer Oil Spray — project instructions

UE4SS Lua mod for **Into the Radius 1 (v2.7)** that makes the cleaning oil spray last longer. Only that item is affected; no game assets are replaced. Design and research: @docs/design.md

## Naming

- Identifier form `LongerOilSpray`: LuaMods folder, `mods.txt` key, zip name, log tag `[LongerOilSpray]`, GitHub repo `ITR-LongerOilSpray`, Lua/PowerShell identifiers.
- Human-readable form **Longer Oil Spray** (with spaces) everywhere a person reads the name: README titles, Nexus title and description, release names, changelog prose, in-game load message text.

## Commands (PowerShell, from repo root)

- `.\scripts\Test-Scaling.ps1` — unit tests for pure Lua modules (skips if `lua` isn't on PATH)
- `.\scripts\Deploy.ps1` — copy `src/` into the game's `LuaMods\LongerOilSpray`
- `.\scripts\Package.ps1` — build `dist\LongerOilSpray-<version>.zip`
- `.\scripts\Setup-DevEnvironment.ps1` — link shared type dumps and stubs, create `local.paths.psd1`

## Layout

- `src/scripts/*.lua` — shipped as `LongerOilSpray/Scripts/`. Entry point `main.lua`. Keep UE4SS-free logic in pure modules (like `scaling.lua`) so it can be tested outside the game.
- Player config is `config.ini`, written by the mod on first load (`config_store.lua`, default text in `ConfigStore.DEFAULT_TEXT`) and never shipped, so updates can't overwrite it. Players never have to add lines by hand: a player setting missing from an existing file is appended at its default on load, so a new one needs an entry in `PLAYER_SETTINGS` (plus `KNOWN_KEYS` and its parsing). `dev/config.ini` (dev flags on) is what `Deploy.ps1` copies; `Deploy.ps1 -FreshConfig` tests the first-run path.
- `types/` — UE4SS Lua type dumps of the game (junction to `..\_shared\types`, gitignored). Search here before guessing any class, field or function: `Grep` for `---@class ABP_OilSpray_C`, `function UInventoryItem:` and so on. `IntoTheRadius.lua` holds the native classes.
- `ue4ss-shared/` — UE4SS API stubs for IntelliSense only.

## Hard rules

- Never `require` anything from `types/` or `ue4ss-shared/` in mod code; they are IntelliSense only.
- Never commit `types/`, `ue4ss-shared/`, `local.paths.psd1` or `dist/`.
- Bump `src/scripts/version.lua` (semver) on every shippable change, and add a `CHANGELOG.md` entry.
- The only always-on console lines in a normal session are the load message from `main.lua` and config warnings (`ConfigStore.logStatus`, for values the player must fix). Everything else goes through `Log.debug` (gated by `debugLogs`) or the probe.
- Lua code style and documentation: see `.claude/rules/lua.md`. Git workflow: see `.claude/rules/git-workflow.md`.

## UE4SS 3.0.1 (ITR repack) gotchas

These were learned on LootMap (`..\LootMap\docs\exploration\`):

- `/Script/` (native) hooks support a pre and a post callback and can be registered at startup. Blueprint (`/Game/`) hooks only run after the function, and their UFunction must already be in memory, so register them after the class loads and find the asset path from a live object rather than guessing.
- Hook params are `RemoteUnrealParam`: read with `:get()`, write with `:set(v)`.
- Wrap every UObject access in `pcall`; a bad access can hard-error the whole mod.
- Strings: use `:ToString()` on `FString`/`FName`; `tostring()` gives `"FString: 0x..."`.
- Some hooks crash the game (LootMap: `RecordStashOpen`, `FireOnStashOpened`). Add one hook at a time and test before stacking more.

## Verifying changes

Claude can run the tests, deploy and read logs, but only the user can play the game (VR). For any behavior change: run tests, deploy, then ask the user to do a specific in-game check and report back, or read `UE4SS.log` afterwards (path: `LuaMods\..\UE4SS.log`). The `in-game-check` skill has the steps. Don't call a game-facing change done until it has been checked in game.

## Workflow

- New features: use the Superpowers flow (brainstorm, then a spec in `docs/superpowers/specs/`, a plan in `docs/superpowers/plans/`, then execute). Small fixes can skip it.
- Releases: use the `release` skill.
