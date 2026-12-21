# Longer Oil Spray

A UE4SS Lua mod for **Into the Radius 1** that makes the cleaning oil spray last longer. It changes only that one item and replaces no game assets, so it works alongside pak mods, including ones that edit `DT_ItemInfos`.

In-game mod folder name: **`LongerOilSpray`**.

Download: [Nexus Mods](https://www.nexusmods.com/intotheradiusvr/mods/615) or [GitHub releases](https://github.com/JoeKnome/ITR-LongerOilSpray/releases). Player instructions: [`packaging/README.md`](packaging/README.md). How it works and what was tested in game: [`docs/design.md`](docs/design.md).

## Quick start (developers)

```powershell
.\scripts\Setup-DevEnvironment.ps1 -SeedTypesFrom ..\LootMap\types   # once
.\scripts\Test-Scaling.ps1                                           # unit tests (needs lua on PATH)
.\scripts\Deploy.ps1                                                 # push to the game
.\scripts\Package.ps1                                                # build dist\LongerOilSpray-<ver>.zip
```

Full setup: [`docs/dev-setup.md`](docs/dev-setup.md). Agent instructions: [`CLAUDE.md`](CLAUDE.md).

## Requirements

- Into the Radius 1 (2.7)
- [UE4SS For ITR1](https://www.nexusmods.com/intotheradiusvr/mods/359)

## License

[MIT](LICENSE)
