# Project Plan

- [x] M1 - Technical feasibility
- [x] M2 - Plugin foundation
- [x] M3 - Automatic application detection
- [x] M4 - Graphical interface
- [x] M5 - Live adjustments and persistence
- [x] M6 - Configuration management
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
- Abrupt Noctalia termination cleanup remains unverified.
- Community-source installation and removal require testing.
- Additional Hyprland and Noctalia versions require compatibility testing.
- Automatic detection of window closures and new application classes requires final verification.

## M3 - Application Discovery
- Running application detection implemented.
- Chromium and Electron runtime classification implemented.
- Installed application discovery implemented.
- XDG desktop entry scanning and deduplication implemented.
- Native application icons and friendly names implemented.
- Automatic refresh implemented; live Kitty window-count increases verified.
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
- Actual scroll adjustment and persistence completed in M5.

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


## M6 - Configuration Management

### Implemented
- Native theme-aware touchpad bar widget.
- Native profile management interface.
- Built-in filesystem browser without external file pickers.
- Custom backup filenames and destinations.
- Directory navigation and folder creation.
- Manual JSON profile backups.
- Backup overwrite confirmation.
- Profile restoration with validation and confirmation.
- Automatic recovery snapshots before reset and restore.
- Dynamic capture of original Hyprland sensitivity.
- Cleanup of plugin-owned window rules during normal deactivation.
- Original sensitivity restoration during normal deactivation.
- Change-aware application refreshing.
- Duplicate service status rendering prevention.
- Defensive slider callback guards.
- Profile reloading when the panel opens.
- Temporary diagnostic cleanup.

### Verified
- Native widget activation.
- Manual backup creation and custom locations.
- Folder creation.
- Manual overwrite and restoration workflow.
- Byte-identical automatic backup before reset.
- Reset of global and category sensitivities.
- Clearing individual overrides during reset.
- Byte-identical restoration of original profiles.
- Restoration without unintended application overrides.
- Slider responsiveness with automatic refresh enabled.
- Live sensitivity persistence.
- Safe deactivation and reactivation.
- Noctalia configuration reload compatibility.
- Hyprland configuration reload compatibility.
- Local symbolic-link removal and reinstallation.
- Preservation of saved profiles during local removal.
- Automatic detection of multiple Kitty windows.
- Plugin lint: 0 errors, 0 warnings.

### Remaining Validation
- Independent file-level overwrite verification.
- Automatic detection of window closures and new application classes.
- Cleanup during abrupt process termination.
- Community-source installation and removal.
- Restoration of a non-default original Hyprland sensitivity.

## M7 - Testing and Release

- [ ] M7.1 - Final source code audit
- [ ] M7.2 - Security and error-handling review
- [ ] M7.3 - Performance and resource usage review
- [ ] M7.4 - Functional regression and compatibility testing
- [ ] M7.5 - README and installation documentation
- [ ] M7.6 - Plugin screenshots
- [ ] M7.7 - MIT license and repository metadata
- [ ] M7.8 - GitHub repository creation and publication
- [ ] M7.9 - Version 0.1.0 release
- [ ] M7.10 - Noctalia community plugin submission preparation
