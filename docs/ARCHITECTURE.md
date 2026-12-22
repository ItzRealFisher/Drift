# Drift architecture

Status: proposed migration. The existing FisherScripts/Drift.lua remains the working source until the active V2.7.0 update is complete.

## Goals

- Maintain one shared interface and configuration system.
- Isolate game-specific code from shared infrastructure.
- Support additional games without rewriting the core.
- Preserve settings, feature defaults, and lifecycle cleanup.
- Keep a single compiled entry point for releases.

## Proposed layout

```text
Drift/
  src/
    main.lua
    core/
      App.lua
      GameRegistry.lua
      Config.lua
      Lifecycle.lua
      Logger.lua
      Version.lua
    ui/
      Theme.lua
      Window.lua
      Components.lua
      Notifications.lua
      StatusHUD.lua
    games/
      mm2/
        Game.lua
        Settings.lua
        UI.lua
      template/
        Game.lua
    shared/
      Math.lua
      Events.lua
  tests/
  scripts/
  dist/
    Drift.lua
  docs/
    ARCHITECTURE.md
  README.md
  CHANGELOG.md
```

Each game owns its own authorized game-specific implementations and tests, rather than introducing game-specific dependencies into the core.

## Module contract

A game adapter declares supported place IDs, defaults, a module ID, and lifecycle methods for initialization and shutdown. The core supplies shared UI, configuration, logging, and cleanup services. Unsupported games must not initialize game-specific code. Game modules should be inert until explicitly initialized.

Use separate namespaces for shared preferences and game-specific preferences. Preserve existing per-account settings through a validated, non-destructive migration. Cancel active tasks and dispose of event connections on shutdown. Never store credentials or webhook secrets in the repository.

## Release strategy

Develop against local source modules and produce a deterministic, single-file release artifact from a pinned source revision. Validate the bundled artifact before publishing it. Keep version information in one authoritative source and preserve existing entry points during migration.

## Migration

1. Wait for the existing V2.7.0 work on FisherScripts to finish.
2. Record the exact source commit and establish a baseline in the new repository.
3. Extract shared UI, configuration, and lifecycle modules incrementally, validating behavior after each step.
4. Move game-specific code behind the game adapter interface.
5. Verify the build artifact and settings migration with authorized test environments.
6. Update the legacy entry point only after explicitly verifying the new release.

This document is a design proposal, not an implementation or a tested release.
