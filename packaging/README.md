# Longer Oil Spray

Makes the cleaning oil spray in Into the Radius last longer. By default a can lasts **3 times** as long. Only the oil spray is affected; no game files are replaced, so it is compatible with item, loot and economy mods.

## Settings

Edit `LongerOilSpray\config.lua`:

- `durationMultiplier` — how many times longer a can lasts. `1` is vanilla, `2` is twice as long. Range 1–100.

Restart the game after changing it.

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
