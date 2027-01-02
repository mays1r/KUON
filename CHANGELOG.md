# Changelog

## 1.2.0 · 2027-01-02 · Personalization

- Keep BLACK ARCHIVE / 異端 or preview Silver Type, Dark Claret and Polar Graphite. Tune colours, opacity, borders, corners, panel and Nimb geometry, and motion. Apply, cancel or restore defaults.
- Save and rename looks in **My themes**. Export a single checked ZIP through KUON Profile. Review the incoming colours before adding it. Duplicate names get a suffix.
- Choose the optional KUON Xcursor pack in Archive, Pearl or Frost. The session builds 37 vector shapes at 15 sizes. Existing cursor choices remain in place.
- Browse local wallpaper thumbnails, import a file or folder and test scaling and dimming full screen. Each output can inherit the shared image or keep its own settings. No bundled wallpaper changed.
- Add optional CPU temperature to the taskbar or Nimb. The existing plugin loader handles settings, ordering and unloading. The folded network tile samples less often.
- Load menus and editors on demand. Reuse Home on repeat visits. Keep 1.1.0 profiles readable across a code rollback. [Test environment and measurements](docs/VALIDATION.md).

## 1.1.0 · 2027-01-01 · Clipboard, Profile & Capture

- **Win+V** opens an opt-in Wayland text history. Search, pin, delete, pause or clear up to 50 in-memory entries. Enter copies and Ctrl+V pastes. Sources that mark secrets are skipped. Existing custom launch keys take precedence. **Win+Shift+Space** still toggles floating.
- **Profile & backups** adds a settings-only portable ZIP, optional wallpaper, detailed review, full local recovery copies and support for older KUON archives.
- Connect a private GitHub repository you own with GitHub CLI. Review every save and restore. KUON verifies the repo, revision and schema and never transfers the clipboard, access grants or application lists.
- **Capture** adds a freehand pen, ovals, five colours and three line weights to region and screen previews. Choose tools with 1–5 and undo with Ctrl+Z.
- Existing profiles, wallpaper choices, plugin preferences and Win gestures survive the update. No new required system packages.

## 1.0.1 · 2027-01-01 · Daily Workflow

- **Win+E** opens the same file manager as Start. A saved assignment on E takes priority and the shortcut guide reflects it.
- Right-click the taskbar for Taskbar, Plugins or Home. Right-click empty wallpaper for Display, Wallpaper or Personalization.
- **Print** and **Win+Shift+S** open KUON Capture. Select a region or display, preview it, add an arrow, frame or text, then copy or save a PNG. Niri captures the focused window only on confirmation. **Ctrl+Print** keeps its quick action.
- Capture runs on demand using `grim` and `wl-clipboard`. Existing profiles, artwork, plugins and single-Win preferences stay in place.

## 1.0.0 · 2026-12-31 · Black Archive

- Open Settings for a live profile header, illustrated plugin shortcut, eight quick links and appearance controls.
- Click **kitty.exe** on the taskbar for CPU usage. Its four animated poses follow the shared system sample and respect reduced motion.
- Find system and network details inside the larger Nimb. Change their location or turn any built-in off in Plugins.
- A folded K marks Start. Cherry blossoms track active and occupied workspaces. Adjust the panel from 36 to 60 px under Personalization → Taskbar.
- Keep existing monitor choices, shortcuts and compact panel height from 0.3.0. Portable backups include panel height and plugin settings.

## 0.3.0 · 2026-12-31 · Extensions

- Added **Settings → Plugins** with two optional panel buttons. Both are off by default. Choose a side, order, update interval and units without restarting KUON.
- System Monitor shows CPU load and memory usage. Network Monitor shows download and upload rates with a shortcut to Network settings. Click either button for details.
- [Plugin API 1](docs/PLUGINS.md) loads trusted built-ins on demand. Monitors share a session sampler. Disabling the last consumer releases its data source.
- Local backups and portable ZIPs now include plugin preferences. Existing 0.2.3 profiles need no migration.

## 0.2.3 · 2026-12-31 · Unified Symbol

- All workspaces now use one eclipse SVG. The active symbol follows the chosen accent. Hover for the number or switch with a click or Win+1…9.
- Removed the icons/numbers selector. The panel keeps your visibility preference and follows Niri workspace and window events. Existing profiles and backups retain the old choice for rollback to 0.2.2.

## 0.2.2 · 2026-12-31 · Personal Profile

- New profiles open compact Start and show BLACK ARCHIVE icons for the active workspace and workspaces with windows. The taskbar follows Niri events on each output. Hover to see the number. Icons, numbers and showing all workspaces are configurable.
- New logins use native Win tap when supported. Older Niri builds offer an optional helper on first login. Upgrading or reinstalling keeps existing settings, shortcuts and consent.
- Updates → About → Backups creates local profile copies, exports portable ZIPs and checks imports before a decision. Restoring requires confirmation and first saves the previous profile. Keyboard access cannot be enabled by an import.
- Backups stay local and work offline. A portable ZIP includes imported photos and is unencrypted.

## 0.2.1 · 2026-12-31

- Tap Win to toggle Start with a native Niri release binding where available. Under Windows & workspaces → Shortcuts, an optional read-only helper adds tap on Niri 26.04 and shows shortcuts while Win is held for 400 ms. Chords cancel the gesture. Win+A and Win+F1 remain available.
- The helper is off by default. It checks the local KUON session with logind and pauses on lock, session changes and focused fullscreen windows. KUON leaves device permissions and group membership unchanged.

- Win+S opens Settings. If a saved shortcut already uses S, it keeps its action and Win+I opens Settings.
- Compact Start opens a narrow column of quick actions. Typing opens the separate search. Pins, the app list and expanded Start remain available.
- Settings opens on Home with wallpaper, accent, size and eight shortcuts. Taskbar options include a date, a 12-hour clock, an accent line and hiding empty workspaces. Wallpapers can be dimmed.
- KUON waits for a late local PipeWire socket before connecting its audio client. Sound can check the session, devices and default volume controls without changing services.
- Version 0.2.0 can read the same profile after rollback. New interface options are stored separately.

## 0.2.0 · 2026-12-30

- Win+I opens eight searchable settings categories with keyboard navigation, Russian and English labels and direct links from the panel.
- Compact Start combines search, pins, the app list, Settings, Files and power actions. The expanded layout remains available.
- Taskbar controls use PipeWire, WirePlumber, NetworkManager, BlueZ and system power services when available. The clock opens the calendar. Mako history is optional.
- Display changes require confirmation within 15 seconds. Backlight and native gamma controls appear on supported systems. Input, tiling, shortcuts and window animations use validated private Niri configuration.
- Configure app defaults and startup for KUON, adjust menu size and accents, or reduce shell and window motion independently. Existing profiles, Nimb timing and the verified updater are preserved.

See [Setup](docs/SETUP.md) and [Tests and limitations](docs/VALIDATION.md).

## 0.1.2 · 2026-12-30

- Nimb opens and closes by changing the visible frame and input region over 264 ms. Moving back reverses the transition. Start, Search, the power menu and panel selections have new transitions. Reduced motion stays instant.
- Win+B opens the default browser. Win+F1 shows grouped shortcuts in Russian or English for the active Niri mode. Win+O returns to the previous workspace. Win+F toggles fullscreen, Win+Shift+F maximizes a column and Win+Shift+Space toggles floating. The alternate layout switch is now Win+Ctrl+Space.
- Settings can apply or restore mouse and touchpad profiles, preview installed cursor themes, change cursor size and import a local JPEG or PNG. Three dark [CC0 photographs](docs/ASSETS.md) join the wallpaper picker. Existing preferences stay in place.
- Updates checks stable GitHub Releases on request. Confirmed installs use a pinned commit, the Arch checks, an independent payload manifest and the existing installer transaction. A session keeps running from its private copy until the next login. The previous installation can be restored offline.
- The [upgrade guide](docs/SETUP.md) covers the first move from 0.1.1. See [validation](docs/VALIDATION.md) for coverage and laptop checks.

## 0.1.1 · 2026-12-29 · Fluid Control

- Moved Nimb to a compact top-centre surface. Its input region follows the visible controls, with a continuous hover path, reversible motion and instant transitions in reduced motion mode. Fullscreen windows cover it.
- Kept the bottom taskbar and removed the old trigger. Reserved a small top margin for tiled windows and short displays.
- Bound Win+Tab to overview and Win+Ctrl+Tab to the previous workspace. Kept Alt+Tab and Alt+Shift+Tab on Niri’s own switcher and made workspaces 1–9 available from login.
- Added native Win release where supported, with Win+A and KUON as fallbacks. Alt+Shift uses release-aware Niri or XKB rules. Updated Controls and the read-only installer diagnostics.
- Tested upgrades from the published 0.1.0 tree, rollback, six display configurations, media controls and an SDDM login cycle. See the [0.1.1 measurements](https://github.com/mays1r/KUON/blob/v0.1.1/docs/VALIDATION.md) and [controls](https://github.com/mays1r/KUON/blob/v0.1.1/docs/CONTROLS.md).

## 0.1.0 · 2026-12-29

First working release of the KUON Black Archive session for Niri.

- A static wallpaper, original KUON mark, shared palette, compact panel and live workspace and task controls.
- Start with localized desktop entries, up to eight favorites, quick actions and confirmed session controls. A separate keyboard-driven search opens with Win+Space.
- Nimb with hover, delayed dismissal, pointer grabs, MPRIS playback, PipeWire volume and conditional backlight controls.
- General, Appearance, Controls and About pages. Russian and English, two wallpaper choices and reduced motion in the shell and compositor.
- A disposable nested preview, user installation with rollback, separate SDDM registration and an uninstall path that preserves the profile.
- Arch-based checks for the installer, shell, compositor, real applications, media controls, timing and idle behavior.

Niri 26.04 uses Win+A for Start. Bare Win is intentionally left unbound.
