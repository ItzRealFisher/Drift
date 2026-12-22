# Changelog

## V2.7.6 — Round startup phase separation

- Treat assigned roles and first available snow token as separate startup and collection phases.
- Keep startup safety active when the coin container is absent or empty; improve verified map geometry recognition before coins appear.
- Added phase diagnostics for role assignment and coin readiness. Existing supported-route and lobby checks remain active.
- Live timing and geometry validation still require in-game testing.

## V2.7.5 — Target picker UI

- Replaced the permanently cramped player list with a searchable dropdown that uses the Target page while expanded.
- Friends in the current server appear first and are marked; other players are sorted alphabetically.
- Friendship checks run asynchronously, and the picker closes after selection. Existing target actions and lifecycle behavior are unchanged.

## V2.7.4 — Teleport pacing setting

- Added a persistent Teleport delay setting (0–10 seconds, in 0.5-second steps).
- The minimum interval applies to farming teleport commands independently of successful coin collection; other movement modes are unchanged.
- Round, bag, character and avoidance checks remain active during the wait.
- Existing position checks are unchanged; the delay is not a guarantee against server rejection.

## V2.7.3 — Simplified farming methods

- The movement dropdown now offers Legit, Smart Walk, Flight and Teleport only.
- Existing saved selections for these methods are unchanged; retired air modes migrate to Flight and Hybrid migrates to Smart Walk.
- Removed the Floating-only height control from the visible settings; existing profile implementations are retained internally.
- No changes to movement speeds, teleport behavior, targeting or avoidance logic.

## V2.7.2 — Avoidance movement fix

- Keep air-mode murderer avoidance on the flight controller, including multi-waypoint escapes and countdown avoidance.
- Replan blocked escape flight instead of falling back to walking; existing floor, collision and map checks remain active.
- Walking modes retain their existing escape follower. Live physics testing remains pending.

## V2.7.1 — Dedicated repository migration

- Published a standalone distribution in the dedicated Drift repository.
- Split the existing application into deterministic, ordered source fragments for incremental refactoring.
- Centralized the release version in `src/core/Version.lua`.
- Preserved the existing settings namespace, behavior and UI.
- Added an explicit single-game registry and an inert adapter template.
- Added a compatibility notice at the original FisherScripts URL.

## V2.7.0 — Farming system expansion

- Nine movement profiles and four target-selection strategies.
- Configurable movement parameters and target settings.
- Existing round and bag detection, lifecycle management and HUD retained.
- Included isolated Studio test fixture; live client tests remain pending.
