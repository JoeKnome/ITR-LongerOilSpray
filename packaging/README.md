# Longer Oil Spray

Makes the cleaning oil spray in Into the Radius last longer. By default a can lasts **3 times** as long. It works alongside item, loot and economy mods.

## Settings

After the first launch with the mod installed, you'll find `LongerOilSpray\config.ini` in the `LuaMods` folder. It has one setting:

- `durationMultiplier`: how many times longer a can lasts. Any number works, decimals included:
  - `3`: three times as long (default)
  - `1`: vanilla
  - `0.5`: half as long
  - `0` or any negative number: infinite, the can never empties

Open the file in Notepad, change the number, save, and restart the game. To go back to the defaults, delete `config.ini` and the mod makes a fresh one next launch.

## Requirements

- Into the Radius, game version 2.7
- [UE4SS For ITR1](https://www.nexusmods.com/intotheradiusvr/mods/359)
- Optional: [Into the Radius VR - Vortex Extension](https://www.nexusmods.com/site/mods/348) if you install mods with Vortex

## Installation

### Vortex

1. Install UE4SS For ITR1 through Vortex.
2. Install this archive with Vortex and deploy.
3. Launch the game and load a save.

### Manual

1. Copy the `LongerOilSpray` folder into `Steam\steamapps\common\IntoTheRadius\IntoTheRadius\Content\Paks\LuaMods\`
2. If `LuaMods\mods.txt` exists, add the line `LongerOilSpray : 1`.
3. Launch the game and load a save.

The UE4SS console should show `[LongerOilSpray] Longer Oil Spray vX.Y.Z loaded`.

## Uninstall

Delete the `LongerOilSpray` folder and its `mods.txt` line. Your cans keep whatever oil they have left.

## My other mods

- [LootMap](https://www.nexusmods.com/intotheradiusvr/mods/614)
- [Fine Detail View](https://www.nexusmods.com/intotheradiusvr/mods/616)
- [Smooth Grab Interactions](https://www.nexusmods.com/intotheradiusvr/mods/617)
