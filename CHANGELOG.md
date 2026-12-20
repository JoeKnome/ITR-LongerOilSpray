# Changelog

All notable changes to Longer Oil Spray. Versions follow semver and match `src/scripts/version.lua`.

## [Unreleased]

## [0.2.1] - unreleased

- Dropping a can mid-spray now ends its session (`OnGripRelease` hook). Before, `OnEndUsed` never fired for a dropped can, so its session stayed open.

## [0.2.0] - unreleased

- Rework: hook the spray actor (`BP_OilSpray_C` `OnUsed` / `ReceiveTick` / `OnEndUsed`) instead of the native durability setters, which UE4SS 3.0.1 can't hook when Blueprints call them (`bSuccess` out param error on every durability change).
- Only the can being sprayed is adjusted: a session opens on that can's `OnUsed` and closes on its `OnEndUsed`. Other cans of the same type are never touched.
- Removed the `sprayTag` config key (no longer needed).

## [0.1.0] - unreleased

- Initial scaffold: native durability hooks scale losses for the cleaning oil spray only; `durationMultiplier` config; dev probe logging.
