---
name: in-game-check
description: Verify a change in Into the Radius by deploying, asking the user to do a specific in-game action, then reading UE4SS.log. Use before calling any game-facing change done, and for the oil spray probe.
---

# In-game check

Only the user can play (VR), so this is a hand-off loop.

1. Make sure the change is deployed (use the `deploy` skill).
2. Find the log: resolve LuaMods from `local.paths.psd1`, then the log is `<LuaMods>\..\UE4SS.log`. Note its current size or last line so you can read only new output afterwards.
3. Ask the user for **one concrete action** and what to report. Be specific about what to do in game and for how long. Example for the probe: "Load a save, pick up a cleaning oil spray, spray continuously for about 5 seconds, release, then tell me when you're done." Then wait for their reply.
4. Read the new part of the log and filter to `[LongerOilSpray]` lines (also show any Lua errors near them).
5. Report what the log shows against what was expected, and say plainly whether the check passed. If it didn't, propose the next experiment rather than guessing a fix.

## Probe-specific reading

With `probe = true` the mod logs `probe <Function> tag=<tag> value=<v> durability=<d>` (rate-limited to once per second per function and tag, with a count of suppressed lines).

- The lines that appear only while spraying identify the spray's **tag** and **drain function**. Record both in `docs/design.md` (Open questions) and set `sprayTag` in `src/config.lua` if it differs.
- Durability falling about 1/multiplier as fast as before means scaling works.
- No lines from any function while spraying means the drain doesn't go through the native setters; see "Fallback" in `docs/design.md`.
