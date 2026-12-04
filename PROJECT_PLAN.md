# Project Plan

- [x] M1 - Technical feasibility
- [x] M2 - Plugin foundation
- [x] M3 - Automatic application detection
- [ ] M4 - Graphical interface
- [ ] M5 - Live adjustments and persistence
- [ ] M6 - Configuration management
- [ ] M7 - Testing and release

## Verified Results
- Kitty per-app scroll control: PASS
- Brave per-app scroll control: PASS
- Plugin lint: PASS
- Local plugin discovery: PASS
- Plugin activation: PASS
- Panel rendering: PASS

## Known Limitations
- Other Electron applications require testing.
- Hot reload and persistence require testing.

## M3 - Application Discovery
- Running application detection implemented.
- Chromium and Electron runtime classification implemented.
- Installed application discovery implemented.
- XDG desktop entry scanning and deduplication implemented.
- Native application icons and friendly names implemented.
- Automatic refresh implemented; final verification pending.
- Panel dimensions increased to 560 x 680.
- Python 3 added as a dependency.
- Manual category overrides moved to M4.
