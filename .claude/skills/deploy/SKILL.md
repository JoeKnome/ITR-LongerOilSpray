---
name: deploy
description: Deploy the current src/ to the game's LuaMods folder for testing. Use when the user says deploy, push to game, or wants to try a change in game.
---

# Deploy to the game

1. Run the unit tests first: `powershell -ExecutionPolicy Bypass -File scripts\Test-Scaling.ps1`. Stop and report if they fail.
2. Deploy: `powershell -ExecutionPolicy Bypass -File scripts\Deploy.ps1`. It copies `dev/config.ini` (dev logs on). Add `-FreshConfig` to delete the game's `config.ini` instead and test the first-run default file (dev logs off then).
   - If it says the LuaMods path is not set, help the user create `local.paths.psd1` from `local.paths.psd1.example`.
3. Tell the user how to load it. If the game is running: UE4SS **Restart All Mods**, or **Ctrl+R** with hot reload enabled. Otherwise: launch the game.
4. Tell them what to look for: the console line `[LongerOilSpray] Longer Oil Spray v<version> loaded (<N>x duration)`. The spray hooks attach later, when the first can exists: with `debugLogs = true` the log shows `spray hooks attached (4/4) on .../BP_OilSpray_C`. A `could not hook` or `spray watcher FAILED` line means something broke; check `UE4SS.log`.
