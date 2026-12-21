# Longer Oil Spray

Makes the cleaning oil spray in Into the Radius last longer. By default a can lasts **3 times** as long. Only the oil spray is affected; no game files are replaced, so it is compatible with item, loot and economy mods.

## Settings

The mod creates `LongerOilSpray\config.ini` the first time the game loads it. Updating the mod never overwrites this file. It contains one setting:

- `durationMultiplier` — how many times longer a can lasts. Any number works, decimals included:
  - `3` — three times as long (the default, also used if the line is missing)
  - `1` — vanilla
  - `0.5` — half as long, for a harder game
  - `0` or any negative number — infinite, the can never empties

  If the value isn't a number, the mod uses `3` and prints a `[LongerOilSpray] WARNING` line in the UE4SS console.

Open the file in any text editor (Notepad works), change only the number, save, and restart the game. To go back to the defaults, delete `config.ini`; the mod writes a fresh one on the next load.

## Requirements

- Into the Radius, game version 2.7
- [UE4SS For ITR1](https://www.nexusmods.com/intotheradiusvr/mods/359). Other UE4SS builds are unsupported.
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

Delete the `LongerOilSpray` folder (and its `mods.txt` line). Existing cans keep whatever oil they had left.
