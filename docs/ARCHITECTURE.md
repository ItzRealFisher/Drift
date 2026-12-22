# Drift architecture

## V2.7.1 migration status

The standalone release is assembled from ordered source fragments. The pre-existing application used shared lexical locals; the initial extraction deliberately preserves those bindings instead of attempting a risky conversion into separately required runtime modules.

`src/main.lua` declares the top-level include order. `src/ui/Window.lua` includes the theme, components, game UI and status HUD inside the existing window function. `scripts/build.py` expands those explicit include directives, substitutes the version from `src/core/Version.lua` and writes `dist/Drift.lua`. The generated file makes no additional module downloads.

| Path | Responsibility |
| --- | --- |
| src/core | App initialization, game registry, settings persistence, logger and lifecycle cleanup |
| src/ui | Shared window shell, theme, component helpers, status HUD, standalone migration notice |
| src/games/mm2 | Existing MM2 defaults, behavior and game UI |
| src/games/template | Inert adapter example, not part of distribution |
| src/shared | Reserved for independently extracted and tested shared utilities |
| tests | Isolated native Vector3 test fixture for owned Studio places |
| scripts | Deterministic assembly and distribution verification |
| dist | Generated public entry point |

## Future adapters

The registry permits only the existing MM2 place. Adding another experience will require a real adapter implementation and dispatch, separate game-specific configuration, and authorized testing. The template is not activated by the current registry.

## Safety and release ordering

Keep the existing per-account settings path and lifecycle cleanup contracts. Build and verify the new distribution first, then modify the legacy compatibility entry point. Never embed credentials or private webhook URLs. The migration notice downloads only the fixed new distribution URL on explicit Continue and supports retries when loading fails.

Baseline: FisherScripts commit 8dd4b1684a339cb587400cbe10915875efba75f4 (V2.7.0).
