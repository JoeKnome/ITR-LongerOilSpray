---
paths:
  - "src/**/*.lua"
  - "scripts/**/*.lua"
---

# Lua standards

Ported from LootMap's Cursor rule `lua-doc-comments.mdc`.

## Document every function

Every Lua function, **including `local` helpers**, gets LuaLS (EmmyLua) annotations directly above it:

1. A short description of purpose and any non-obvious behavior, constraints or side effects (I/O, hooks, game thread).
2. `--- @param name type` for **every** parameter. Use `any` only when UE4SS userdata really has no better type; `type|nil` when nil is allowed.
3. `--- @return type` for every return value (one line per value).

Module-level public API (`function M.foo`) and module tables are documented the same way. Don't skip "obvious" locals. Keep comments accurate when behavior changes, in the same edit.

```lua
--- Scale a durability change. Drops shrink by the multiplier; rises pass through.
--- @param current number durability before the change
--- @param target number durability the game moved to
--- @param multiplier number parsed multiplier (> 0, math.huge = infinite)
--- @return number adjusted value to set
function Scaling.scaleSet(current, target, multiplier)
```

## Also

- Bump `src/scripts/version.lua` on every shippable edit.
- Console output goes through `Log.debug` (or `Log.always` for the load line, config warnings and hard errors only).
- Never `require` type dumps or `ue4ss-shared` stubs.
- Put logic that doesn't touch UE4SS in a pure module and cover it in `scripts/Test-Scaling.ps1` (or a sibling test script).
