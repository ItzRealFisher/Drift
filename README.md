# Drift

Drift V2.7.4 lives in this dedicated repository. Existing per-account settings are preserved.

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

Existing account settings remain at `Drift/Settings_<UserId>.json`. The migration does not rename or reset them. V2.7.2 keeps flight-mode avoidance on the flight controller rather than falling back to walking. If no supported escape route is available, it replans. Roblox client integration and executor-specific clipboard behavior still require testing.
