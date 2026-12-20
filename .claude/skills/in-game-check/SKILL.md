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

With `probe = true` the mod logs one pair of lines per spray of one can:

- `probe start can=<key> tag=<tag> durability=<d>` on that can's `OnUsed`
- `probe end (<OnEndUsed|OnGripRelease>) can=<key> durability <start> -> <end>, refunded <r> (<ticks> ticks, <writes> writes)` on its `OnEndUsed`, or `OnGripRelease` if dropped mid-spray

Reading them:

- No `spray hooks attached` line: the class was never seen or registration failed. Look for `could not hook`.
- `start` without `end`: neither `OnEndUsed` nor `OnGripRelease` fired; the session stays open. That's a bug.
- `writes` > 0 and the can's drop about 1/multiplier of vanilla (vanilla: ~20% of a fresh can in ~5 s) means scaling works. Writes > 0 but a vanilla-speed drop means the direct `Durability` write doesn't stick.
- Only the sprayed can's key should appear. Record findings under Probe results in `docs/design.md`.
