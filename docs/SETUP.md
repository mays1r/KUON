# Setting up KUON 1.0.1

KUON runs as a separate Wayland session on Arch Linux or CachyOS. It also offers a disposable preview from your current desktop.

## Upgrading from 1.0.0

Open **Win+I → Updates → Check → Update** in KUON. Sign out and back in to load the new shell. Your current shortcuts, applications, wallpaper, input preferences and shared SDDM entry stay in place.

To update manually, sign out of KUON and run these commands as your regular user in another desktop.

```sh
git clone --depth 1 --branch v1.0.1 https://github.com/mays1r/KUON.git KUON-1.0.1
cd KUON-1.0.1
./install --check && ./install
```

The installer compares file hashes and keeps your profile. Leave the existing session registration in place. Sign back into KUON.

## Daily workflow

**Win+E** calls the same Files action as Start. KUON uses your preferred file manager or the system handler for folders. Existing remaps on E win. Right-click the [taskbar](screenshots/panel-menu.png) or [empty wallpaper](screenshots/desktop-menu.png) to jump to specific settings. Use Esc or click outside to dismiss.

For [KUON Capture](screenshots/capture.png), install `grim` and `wl-clipboard` from Arch if missing. `./install --deps` includes them on new installations. The graphical updater leaves system packages alone. Without `grim`, the capture panel offers Niri's native picker. Without `wl-copy`, you can still save a region to disk.

- Press **Print** or **Win+Shift+S**. Drag on the desired monitor, or choose **Full screen** on that monitor. Each display has its own scale. A selection stays on one display.
- Draw an arrow or a frame, or click to type a caption and press Enter. **Ctrl+Z** undoes the last mark. **Backspace** reselects. **Ctrl+C** copies the PNG. **Ctrl+S** saves it to `Screenshots` under your XDG Pictures folder, usually `~/Pictures/Screenshots`. **Esc** cancels the caption or capture.
- **Window** shows the focused window's title. Niri takes that shot only after confirmation, and always copies it, including when saving. Markup is available for regions and screens. **Ctrl+Print** keeps Niri's quick full-screen action.
- Capture holds screen frames in memory while open. It makes no network requests. On close the worker exits and the frame buffers are released. After copying, the clipboard owner retains the chosen PNG until the clipboard changes.

## Checking laptop audio

For a read-only check of your laptop's audio graph, run `python3 -IB kuon/lib/audio_check.py` in the unpacked folder **outside** preview. Check for `online`, `policy`, the number of sinks and sources, and the ability to read each default volume. A null value means the probe was unavailable. The report does not include device identifiers or stream names. A working graph does not establish that the speakers are audible.

## First install and packages

Follow the [quick start](../README.md). `./install --check` checks the source manifest, destination, profile, Niri parser, Foot and Python dependencies. It prints the proposed changes, available graphics devices and actual shortcut mode without writing user files. It cannot identify the active GPU from device names alone.

If a required Arch package is missing, `./install --deps` displays a separate `pacman -S --needed` command for review. It requires `YES` and sudo. The GUI never invokes this command. After installing the required packages, run the check again. Use distribution runtimes with Niri 26.04+, Quickshell 0.3.2+ and Foot 1.23+. GdkPixbuf and libXcursor provide local image validation and cursor previews.

- PipeWire and WirePlumber supply audio. An MPRIS player supplies its own transport controls.
- NetworkManager handles Ethernet and Wi-Fi. Existing networks use their saved profiles. New connections are temporary. For Bluetooth use BlueZ with a running pairing agent for interactive prompts. Authorization follows system policy.
- UPower provides battery details. Power profiles need a compatible power-profiles-daemon service. Brightness requires an accessible backlight and `brightnessctl`. Night light needs compositor support for Wayland gamma control and exclusive access to the output ramps.
- Noto Sans, Noto Sans CJK and an installed monospace font supply the intended typography. X11 applications may need `xwayland-satellite`.
- The history button needs a running Mako with its history API. If Mako starts later, open the calendar to refresh detection. Notifications and locking rely on external services. KUON does not start a second notification server or configure automatic screen locking. See the [sleep and hardware limitations](VALIDATION.md).

`./install` updates only your copy under `~/.local/share/kuon`. `./install --register-session` registers the shared entry for an existing SDDM after confirmation. It manages `/usr/local/libexec/kuon-session` and `/usr/share/wayland-sessions/kuon.desktop`. Each user needs their own installation. Your default session, SDDM theme, GTK settings, AngelOS and normal Niri configuration stay unchanged.

## Preview and controls

`./preview` runs nested inside an existing Wayland or X11 desktop. It creates a private runtime directory, D-Bus session and profile, without access through KUON controls to host audio, radios, display changes, physical brightness, system power actions or release installation. Imported files in this mode disappear with the temporary profile. Applications you launch run as your user and can still access your home directory. Your host desktop may intercept some shortcuts.

| Action | Login | Preview |
| --- | --- | --- |
| Start | Win alone on eligible builds, Win+A or KUON | Alt+A or KUON |
| Search / default browser | Win+Space / Win+B | Alt+Space / Alt+B |
| Settings / shortcut help | Win+S or Win+I / Win+F1 | Alt+S or Alt+I / Alt+F1 |
| Nimb | Win+N or hover at the top centre | Alt+N or hover |
| Terminal | Win+T or Win+Enter | Alt+T or Alt+Enter |
| Overview | Win+Tab or Win+W | Alt+W |
| Next / previous window | Alt+Tab / Alt+Shift+Tab | Alt+Tab / Alt+Shift+Tab |
| Switch keyboard layout | Alt+Shift when available, Win+Ctrl+Space | Alt+Shift when available, Alt+Ctrl+Space |

### Win tap and hold

Open **Windows & workspaces → Shortcuts** in a KUON login. A native Niri release binding takes priority for a single Win tap. The optional helper adds tap on Niri 26.04 and hold on either build. A short tap toggles Start. Holding Win for 400 ms shows shortcuts until release. Other keys cancel the gesture. Use **Win+F1** for an interactive list.

On a build without native release bindings, a new profile offers [Enable or Keep Win+A](screenshots/win-offer.png) on first login. Either choice can be changed later. An existing profile keeps its choice, including when reinstalling the session. The evdev helper is off by default and unavailable in preview. It requires existing read access to keyboard devices on the active seat and a local, unlocked KUON session verified by logind. It opens devices read-only, never grabs input, records or forwards keystrokes, and sends only fixed UI actions and status to the shell. Locking, switching sessions, focusing a fullscreen window, turning the setting off or exiting the shell closes the input handles. KUON never changes groups or device permissions. If access is unavailable, use **Win+A** or the KUON button.

See [Сочетания клавиш](CONTROLS.md) for the full mapping.

## Preferences

Press **Win+S** or **Win+I** to open Home. A saved custom binding on S takes priority. [Home](screenshots/settings.png) has live CPU and memory meters when a system feed is available. Click the kitten for Plugins or the version for About. Change the wallpaper, accent and menu size or open a frequently used setting. Type a setting name in English or Russian. Use ↑ and ↓ to select a search result, Enter to open it and Ctrl+F to search again. Ctrl+Q and Ctrl+E switch tabs. Tab and Shift+Tab move focus. A focused slider uses the arrow keys. Escape dismisses the current dialog or view.

- **System** lists connected displays and available modes. Confirm the result within 15 seconds or KUON will restore the previous settings. Only confirmed choices enter `outputs.json`. Select audio devices and power profiles where available.
- **Devices** keeps separate mouse and touchpad settings, keyboard layouts and repeat controls. Preview installed Xcursor themes before applying. Some applications cache cursors until the next login.
- **Network & Bluetooth** shows devices known to the system. Bluetooth scanning ends when you leave the page or after 25 seconds.
- **Personalization** selects the accent, element size, [taskbar height](screenshots/taskbar-options.png) from 36 to 60 logical pixels, task labels, empty workspaces, accent line, clock format, date, Start layout and language. Choose a background, dimming and scaling mode or import a JPEG or PNG up to 32 MiB, 40 megapixels and 12,000 pixels per side. KUON keeps its own copy.
- **Windows & workspaces** configures layout, focus, motion and selected shortcuts. Niri validates generated files in KUON’s session directory. Interface and window motion can be changed independently. The KUON motion switch also stops the cat animation.
- **Applications** manages pins, KUON launch defaults and KUON-only startup. It leaves XDG associations alone.
- **Accessibility** shares size and motion settings with the other pages.
- **[Plugins](screenshots/plugins.png)** lets you move, reorder and disable built-ins. New profiles show [kitty.exe](screenshots/cat.png) before the status icons. Click it to see real CPU usage. [Nimb](screenshots/nimb.png) hosts the system and network monitors by default. Click a tile for details. Escape returns to the overview, then closes it. Select **Left** or **Right** to put either monitor on the taskbar. The arrows change the order within a location.
- **Updates** includes version information, hardware details, the updater and local profile backups.

New profiles use compact Start and show [a cherry blossom](screenshots/workspaces.png) for the active workspace and each workspace with windows. The active symbol uses your accent colour. Hover for the workspace number, click to switch or press Win+1…9. The [Show all workspaces](screenshots/taskbar-options.png) preference under **Personalization → Taskbar** keeps its saved value.

KUON keeps preferences in `~/.config/kuon/` through upgrades, rollback and reinstallation. The formats of `settings.json`, `personal.json`, `desktop.json`, `interface.json`, `outputs.json` and `win.json` stay compatible with 0.3.0. KUON uses existing `plugins.json` settings until the first change, then saves [module preferences](PLUGINS.md) in `extensions.json`. An existing compact panel starts at 36 px, the standard panel at 44 px. Choosing a height creates `panel.json`. Version 0.3.0 ignores both new files and reads its original choices after rollback. The panel ignores the former icon or number choice. KUON keeps an existing `workspaces.json` in the profile and local backups for rollback.

## Profile backups

Open **Win+I → Updates → About → [Backups](screenshots/backups.png)** or search Settings for “backup”.

1. **Create backup** saves a private ZIP in `~/.local/state/kuon/backups/`. Choose an entry and **Export ZIP** to copy it to a folder you select. Store an exported copy on another device to survive a disk failure.
2. **Import ZIP** opens the file picker. Select a KUON ZIP, choose **Check archive** and [review](screenshots/backup-review.png) the language, file counts and startup applications. **Import without restoring** adds a local copy and leaves the active profile unchanged.
3. Choose a local copy and **Restore…** or continue directly from the import review. Only **Replace profile** changes the current settings. KUON rechecks both profiles and saves **Before restore** first. Use that entry to undo. Existing wallpaper files stay on disk. Sign in again for display choices and startup applications.
4. Win keyboard access needs local consent. Restoring a backup from another system cannot enable the evdev helper. To opt in, use **Windows & workspaces → Shortcuts**.

Only the KUON settings listed above and imported JPEG/PNG files in `wallpapers/` are included. This covers pins, shortcuts, device preferences, startup application IDs, built-in plugin settings, per-display preferences and all KUON wallpaper imports. Other files such as credentials, keys and history are left out. Images retain their original metadata. The ZIP is **unencrypted**. Keep it private and only restore a trusted copy. SHA-256 detects content changes against the included manifest and cannot prove who created the archive.

Backups work offline. KUON never uploads this profile. The portable format accepts up to 512 data files and 1 GiB in total, with 32 MiB per wallpaper. Preview uses a temporary store and restricts exports to its disposable folder.

## Updating and restoring

In an installed session, open **Settings → Updates → Check**. The check contacts the [official repository](https://github.com/mays1r/KUON) on demand. It shows the latest stable version, abbreviated commit ID and release notes. Select **Update** to install a newer verified release. Preview can only check.

The updater resolves a stable `vX.Y.Z` tag to a full commit ID and requires a successful main-branch push run of the Arch workflow for that commit. At installation it repeats the pin check. It retrieves the archive and manifest by that ID from GitHub over HTTPS. It checks the archive prefix, commit comment, paths, entry types, version, file list and SHA-256 digests before installation. The currently running installer handles staging and backups. No installer script from the download runs. The trust boundary is the official GitHub repository and its CI. There is no separate offline signing key.

Installation stops on a changed release, unsafe paths, modified managed files, insufficient space or missing dependencies. Check the reported cause before retrying. A failed file replacement restores the previous files. On success the current session keeps its own copy in the runtime directory. Sign out and back in when ready.

**Restore** on the updater page rolls back the installed code. It asks for confirmation and uses the latest eligible backup under `~/.local/share/.kuon-backups/`. It verifies the backup and unchanged installed files offline. If you need to restore manually, sign out of KUON, run `./uninstall` from the checkout matching the installed version, then run `./install` from a clean [1.0.0 checkout](https://github.com/mays1r/KUON/tree/v1.0.0). Keep the shared session registration.

## Removal

From another desktop, run `./uninstall --check` to review the plan, then `./uninstall`. To remove the shared SDDM entry too, first use `./uninstall --unregister-session` if no other user needs it. Profiles, imported pictures, backup directories, unrelated files and system packages are preserved.
