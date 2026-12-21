# Changelog

All notable changes to Longer Oil Spray. Versions follow semver and match `src/scripts/version.lua`.

## [Unreleased]

## [0.4.0] - unreleased

- Settings move from `config.lua` to `config.ini` (`durationMultiplier = 3`), a plain file that's hard to break: comments, quotes, any letter case and Notepad's line endings all work, and one bad line doesn't affect the others.
- The mod creates `config.ini` with defaults on first load and the zip no longer ships a config, so updating the mod keeps the player's value.
- Warnings (shown even with debug logs off) now also cover unknown setting names, such as a misspelled `durationMultiplier`, and lines that can't be read. Each warning gives the line number.

## [0.3.0] - unreleased

- `durationMultiplier` accepts any number: decimals below 1 make a can run out faster, and 0 or any negative number makes it infinite. No more 1–100 range.
- A missing value still means 3. A value that isn't a number (including an unquoted word, or a config.lua that can't be read) falls back to 3 and prints a `WARNING` line even with `debugLogs` off.
- Faster drain stops a hair above empty and lets the game empty the can itself, so empty cans are handled as in vanilla.

## [0.2.1] - unreleased

- Dropping a can mid-spray now ends its session (`OnGripRelease` hook). Before, `OnEndUsed` never fired for a dropped can, so its session stayed open.

## [0.2.0] - unreleased

- Rework: hook the spray actor (`BP_OilSpray_C` `OnUsed` / `ReceiveTick` / `OnEndUsed`) instead of the native durability setters, which UE4SS 3.0.1 can't hook when Blueprints call them (`bSuccess` out param error on every durability change).
- Only the can being sprayed is adjusted: a session opens on that can's `OnUsed` and closes on its `OnEndUsed`. Other cans of the same type are never touched.
- Removed the `sprayTag` config key (no longer needed).

## [0.1.0] - unreleased

- Initial scaffold: native durability hooks scale losses for the cleaning oil spray only; `durationMultiplier` config; dev probe logging.
