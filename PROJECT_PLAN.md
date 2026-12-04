# Project Plan

- [x] M1 - Technical feasibility
- [x] M2 - Plugin foundation
- [x] M3 - Automatic application detection
- [x] M4 - Graphical interface
- [x] M5 - Live adjustments and persistence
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

## M4 - Graphical Sensitivity Controls
- Global, Chromium and Electron sliders implemented.
- Individual application overrides implemented.
- Category inheritance implemented.
- Application search and filters verified.
- Manual runtime classification verified.
- Individual and global reset controls verified.
- Native Noctalia theme adaptation verified.
- Actual scroll adjustment and persistence deferred to M5.

## M5 - Live Adjustments and Persistence
- Native Hyprland scroll sensitivity integration implemented.
- Global and per-application sensitivity controls working.
- Chromium and Electron category inheritance implemented.
- Persistent JSON profile storage implemented.
- Native Noctalia background service implemented.
- Automatic restoration after Hyprland reload verified.
- Automatic restoration after full reboot verified.
- Installed application rules restored without opening the panel.
- Unnecessary periodic profile writes removed.
- Actual scrolling in additional Electron apps pending final testing.
- Detection of previously unknown runtimes pending final testing.
