# Drift

Drift V2.7.1 lives in this dedicated repository. The migration preserves the V2.7.0 application and its per-account settings.

## Public entry point

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/ItzRealFisher/Drift/main/dist/Drift.lua?t=" .. os.time()))()
```

The existing FisherScripts URL remains available as a migration notice with Copy, Continue and Close options. It does not automatically execute the new release.

## Development

- Edit the ordered source files in `src/`, not the generated distribution.
- Build using Python 3.9+: `python scripts/build.py`.
- Verify a clean distribution: `python scripts/build.py --check`.
- `src/ui/Notifications.lua` is the standalone legacy migration notice.
- Test the migration UI with Lua 5.4: `lua tests/MigrationNotice.mock.lua`.
- See [architecture](docs/ARCHITECTURE.md), [changelog](CHANGELOG.md), and [Studio algorithm checks](tests/DriftFarmProfiles.studio.lua).

The release preserves the original game restriction. Additional game adapters are not yet implemented. Use only where permitted by the experience owner and platform rules.

## Settings and testing

Existing account settings remain at `Drift/Settings_<UserId>.json`. The migration does not rename or reset them. This release preserves the application logic from V2.7.0 apart from the version identifiers, registry check and migration-notice cleanup hook. Roblox client integration and executor-specific clipboard behavior still require testing.
