# Changelog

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
