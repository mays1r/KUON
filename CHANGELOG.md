# Changelog

## 0.1.1 · 2026-12-29 · Fluid Control

- Moved Nimb to a compact top-centre surface. Its input region follows the visible controls, with a continuous hover path, reversible motion and instant transitions in reduced motion mode. Fullscreen windows cover it.
- Kept the bottom taskbar and removed the old trigger. Reserved a small top margin for tiled windows and short displays.
- Bound Win+Tab to overview and Win+Ctrl+Tab to the previous workspace. Kept Alt+Tab and Alt+Shift+Tab on Niri’s own switcher and made workspaces 1–9 available from login.
- Added native Win release where supported, with Win+A and KUON as fallbacks. Alt+Shift uses release-aware Niri or XKB rules. Updated Controls and the read-only installer diagnostics.
- Tested upgrades from the published 0.1.0 tree, rollback, six display configurations, media controls and an SDDM login cycle. See the [measurements](docs/VALIDATION.md) and [controls](docs/CONTROLS.md).

## 0.1.0 · 2026-12-29

First working release of the KUON Black Archive session for Niri.

- A static wallpaper, original KUON mark, shared palette, compact panel and live workspace and task controls.
- Start with localized desktop entries, up to eight favorites, quick actions and confirmed session controls. A separate keyboard-driven search opens with Win+Space.
- Nimb with hover, delayed dismissal, pointer grabs, MPRIS playback, PipeWire volume and conditional backlight controls.
- General, Appearance, Controls and About pages. Russian and English, two wallpaper choices and reduced motion in the shell and compositor.
- A disposable nested preview, user installation with rollback, separate SDDM registration and an uninstall path that preserves the profile.
- Arch-based checks for the installer, shell, compositor, real applications, media controls, timing and idle behavior.

Niri 26.04 uses Win+A for Start. Bare Win is intentionally left unbound.
