# Changelog

All notable changes to Longer Oil Spray. Versions follow semver and match `src/scripts/version.lua`. Each version's list is also its Nexus Mods changelog, so write entries for players.

## [Unreleased]

## [1.0.0] - 2026-12-20

- First release. Cleaning oil spray cans last 3 times as long by default.
- Only the can you are spraying is affected. Other cans, and every other item, are untouched.
- Set durationMultiplier in LongerOilSpray\config.ini to any number: 1 is vanilla, decimals below 1 make cans run out faster, and 0 or a negative number makes them infinite.
- config.ini is created on first launch and is never overwritten by updates.
- Mistakes in config.ini (a value that isn't a number, a misspelled setting) fall back to the default and print a warning in the UE4SS console.
- No game files are replaced, so the mod works alongside item, loot and economy mods, including ones that edit DT_ItemInfos.
