# Setting up KUON 1.2.0

KUON runs as a separate Wayland session on Arch Linux or CachyOS. It also offers a disposable preview from your current desktop.

## Upgrading from 1.1.0

Open **Win+I → Updates → Check → Update** in KUON. Sign out and back in to load the new shell. Your current shortcuts, applications, wallpaper, input preferences and shared SDDM entry stay in place.

To update manually, sign out of KUON and run these commands as your regular user in another desktop.

```sh
git clone --depth 1 --branch v1.2.0 https://github.com/mays1r/KUON.git KUON-1.2.0
cd KUON-1.2.0
./install --check && ./install
```

The installer compares file hashes and keeps your profile. Leave the existing session registration in place. Sign back into KUON.

## Personalization

**Win+I → Personalization → Appearance** previews colours across KUON. Choose [Dark Claret](screenshots/dark-claret.png), Silver Type, [Polar Graphite](screenshots/theme-polar.png) or Black Archive. Click a swatch and enter a six-digit HEX value or use the RGB sliders. The editor protects text contrast. Shape controls opacity, borders, corners and transition speed. Panel & Nimb controls size, opacity and Nimb timing. The reduced motion setting still takes priority.

Choose **Apply** or press **Ctrl+Enter** to keep the preview and update the Niri focus ring. **Cancel** or leaving the page discards the draft. **Defaults → Apply** restores the original appearance. Wallpaper, cursor and application settings are independent.

- **My themes** stores up to 24 named looks, including the current preview. Choose a saved name to try it. The pen renames it. Removing a theme requires a second click.
- **Import and export via Profile → Theme** selects one saved look. Create a backup and choose **Export ZIP**. On a second installation use **Updates → Profile & backups → Import ZIP**. [Review the colours](screenshots/theme-review.png) and select **Add theme**. A name collision adds a number. The current appearance stays active.
- **[Wallpaper](screenshots/wall-gallery.png)** starts on Shared. Pick a connected display to override its image, Fill, Fit or Stretch mode and dimming. **Use shared** removes that override. Click a tile to select it, or use its expand button or Space to inspect the image full screen. Escape discards this preview.
- **Add folder** imports visible JPEG and PNG files in one directory, skips links, subfolders, invalid files and duplicates, and leaves the current selection alone. The library holds checked copies under `~/.config/kuon/wallpapers/`. It reserves space for a full backup. Original files are untouched.
- **[Devices → Cursor](CURSORS.md)** offers three KUON variants in addition to system packs. Size and theme are independent. The installer makes no global cursor changes.

## Daily workflow

**Win+E** calls the same Files action as Start. KUON uses your preferred file manager or the system handler for folders. Existing remaps on E win. Right-click the [taskbar](screenshots/panel-menu.png) or [empty wallpaper](screenshots/desktop-menu.png) to jump to specific settings. Use Esc or click outside to dismiss.

Press **Win+V** for [Clipboard](screenshots/clipboard.png). Choose **Enable history** to listen for new Wayland text selections using `zwlr_data_control_manager_v1`. KUON keeps up to 50 entries of up to 64 KiB each in shell memory. Type to filter, use the arrows, press Enter to copy, then **Ctrl+V** in the target app. **Ctrl+P** pins, **Delete** removes an entry when the search is empty, and **Esc** closes the panel. Clearing includes pins and leaves the system clipboard alone. Floating windows use **Win+Shift+Space**. Custom V assignments take priority.

**Settings → System → Clipboard** controls consent and pause on this device. Pause stops the listener until resumed. The initial selection at login, opt-in and resume is skipped. Disabling history, restarting the shell or signing out drops entries. KUON skips marked secrets, file lists, images and primary selection. Some apps leave passwords unmarked. Pause before copying private data.

For [KUON Capture](screenshots/markup.png), install `grim` and `wl-clipboard` from Arch if missing. `./install --deps` includes them on new installations. The graphical updater leaves system packages alone. Without `grim`, the capture panel offers Niri's native picker. Without `wl-copy`, you can still save a region to disk.

- Press **Print** or **Win+Shift+S**. Drag on the desired monitor, or choose **Full screen** on that monitor. Each display has its own scale. A selection stays on one display.
- Select the arrow, frame, oval, freehand pen or text with **1–5**. Pick a colour and cycle the line sample through 2, 4 and 7 px. Press Enter to finish a caption. **Ctrl+Z** undoes the last mark. **Backspace** reselects. **Ctrl+C** copies the PNG. **Ctrl+S** saves it to `Screenshots` under your XDG Pictures folder, usually `~/Pictures/Screenshots`. **Esc** cancels the caption or capture.
- **Window** shows the focused window's title. Niri takes that shot only after confirmation, and always copies it, including when saving. Markup is available for regions and screens. **Ctrl+Print** keeps Niri's quick full-screen action.
- Capture holds screen frames in memory while open. It makes no network requests. On close the worker exits and the frame buffers are released. After copying, the clipboard owner retains the chosen PNG until the clipboard changes.

## Checking laptop audio

For a read-only check of your laptop's audio graph, run `python3 -IB kuon/lib/audio_check.py` in the unpacked folder **outside** preview. Check for `online`, `policy`, the number of sinks and sources, and the ability to read each default volume. A null value means the probe was unavailable. The report does not include device identifiers or stream names. A working graph does not establish that the speakers are audible.

## First install and packages

Follow the [quick start](../README.md). `./install --check` checks the source manifest, destination, profile, Niri parser, Foot and Python dependencies. It prints the proposed changes, available graphics devices and actual shortcut mode without writing user files. It cannot identify the active GPU from device names alone.

If a required Arch package is missing, `./install --deps` displays a separate `pacman -S --needed` command for review. It requires `YES` and sudo. The GUI never invokes this command. After installing the required packages, run the check again. Use distribution runtimes with Niri 26.04+, Quickshell 0.3.2+ and Foot 1.23+. GdkPixbuf and libXcursor provide local image validation and cursor previews. Rendering the optional KUON cursor pack also uses the system librsvg, Cairo and GObject libraries.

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
| Clipboard / toggle floating | Win+V / Win+Shift+Space | Alt+V / Alt+Shift+Space |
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
- **[Plugins](screenshots/plugins.png)** lets you move, reorder and disable built-ins. New profiles show [kitty.exe](screenshots/cat.png) before the status icons. Click it to see real CPU usage. [Nimb](screenshots/nimb.png) hosts the system and network monitors by default. Click a tile for details. Escape returns to the overview, then closes it. Select **Left** or **Right** to put either monitor on the taskbar. The arrows change the order within a location. CPU temperature is optional and starts disabled. It reads the Linux package sensor at a selectable interval of 2, 5 or 10 seconds. Missing sensors show a dash.
- **Updates** includes version information, hardware details, the updater, local ZIP backups and an optional private GitHub connection.

New profiles use compact Start and show [a cherry blossom](screenshots/workspaces.png) for the active workspace and each workspace with windows. The active symbol uses your accent colour. Hover for the workspace number, click to switch or press Win+1…9. The [Show all workspaces](screenshots/taskbar-options.png) preference under **Personalization → Taskbar** keeps its saved value.

KUON keeps preferences in `~/.config/kuon/` through upgrades, rollback and reinstallation. The 1.2.0 appearance, display wallpaper overrides and temperature module use `style.json`, `wallpapers.json` and `sensors.json`. Version 1.1.0 ignores these files after a rollback. Select a system cursor before rolling back if the earlier release will need that cursor. KUON uses existing `plugins.json` settings until the first change, then saves [module preferences](PLUGINS.md) in `extensions.json`. An existing compact panel starts at 36 px, the standard panel at 44 px. Choosing a height creates `panel.json`. Version 0.3.0 ignores both new files and reads its original choices after rollback. The panel ignores the former icon or number choice. KUON keeps an existing `workspaces.json` in the profile and local backups for rollback.

## Profile backups

Open **Win+I → Updates → [Profile & backups](screenshots/profile.png)** or search for “backup”. Local ZIPs work offline, including in the temporary preview.

1. **Settings** saves language, appearance, saved themes, panel, animations, shortcuts, window layout and built-in plugin settings. **+ current wallpaper** also saves the selected built-in name or original imported image. **Full backup** includes local KUON device and app choices, display settings, cursor, per-output wallpaper choices and all imported wallpapers. **Theme** exports just one saved look.
2. **Create backup** adds a snapshot under `~/.local/state/kuon/backups/`. Select it and choose **Export ZIP** to copy it elsewhere. Keep a separate copy off the device.
3. **Import ZIP → Check archive** opens a [review](screenshots/profile-review.png). Use **Show changes** before applying. **Import without restoring** adds a copy to the list without changing settings. Format 1 backups from older versions are supported as full local copies.
4. Choose **Restore…**, review and confirm. Format 2 merges only the portable fields. KUON verifies the archive, current profile and generated Niri config, makes a full **Before restore** copy and rolls back on a write or reload failure. Existing images stay on disk. Sign in again for display and startup changes.

ZIPs are unencrypted. Keep them private and only restore a trusted file. Images retain metadata. SHA-256 detects changes relative to the enclosed manifest but cannot prove authorship. The local limit is 512 data files, 1 GiB total and 32 MiB per wallpaper. Clipboard history, clipboard consent and the GitHub link are excluded from every archive. Restoring cannot turn on keyboard access.

### Private GitHub transfer

The private transfer includes active style values. Saved theme names and their library, cursor, machine-specific display overrides and the rest of the image folder stay local. Only a separate opt-in can include the current shared wallpaper.

- This optional feature uses `/usr/bin/gh` from `github-cli` in a KUON login. Sign in using `gh auth login` with a working OS credential store. If the CLI proposes plaintext storage, cancel and configure your keyring first. KUON never requests a token.
- Choose **GitHub**, enter the name of a separate private repository you own, such as `owner/kuon-save`, and select **Verify and connect**. It must be writable, unarchived and independent of any fork. KUON records the name and repository ID on this device. Connecting sends no profile data.
- **Save…** previews a portable snapshot. Check the fields and explicitly choose **Send ZIP** to write `kuon-profile.zip` on the default branch. Wallpaper transfer starts off. Enabling it for a custom image sends the original with its metadata. Git keeps previous revisions even if you later exclude the image.
- **Restore…** checks the portable format and compares settings. Enable wallpaper transfer first if you also want the saved image. Review and confirm to restore with a local undo copy. After reinstalling, reconnect the same repository.
- Transfers are manual. Each verifies identity, ownership, privacy, permissions, format and revision. A stale review is refused. GitHub must accept the previous blob ID for a replacement. Review conflicts again before deciding which copy to keep. KUON uses only the Contents and blob APIs for file data. It never clones a repository or runs downloaded code.
- **Disconnect** forgets the local link. It leaves the remote history and GitHub CLI login intact. App lists, hardware settings, access grants and local full backups are never uploaded.

## Updating and restoring

In an installed session, open **Settings → Updates → Check**. The check contacts the [official repository](https://github.com/mays1r/KUON) on demand. It shows the latest stable version, abbreviated commit ID and release notes. Select **Update** to install a newer verified release. Preview can only check.

The updater resolves a stable `vX.Y.Z` tag to a full commit ID and requires a successful main-branch push run of the Arch workflow for that commit. At installation it repeats the pin check. It retrieves the archive and manifest by that ID from GitHub over HTTPS. It checks the archive prefix, commit comment, paths, entry types, version, file list and SHA-256 digests before installation. The currently running installer handles staging and backups. No installer script from the download runs. The trust boundary is the official GitHub repository and its CI. There is no separate offline signing key.

Installation stops on a changed release, unsafe paths, modified managed files, insufficient space or missing dependencies. Check the reported cause before retrying. A failed file replacement restores the previous files. On success the current session keeps its own copy in the runtime directory. Sign out and back in when ready.

**Restore** on the updater page rolls back the installed code. It asks for confirmation and uses the latest eligible backup under `~/.local/share/.kuon-backups/`. It verifies the backup and unchanged installed files offline. If you need to restore manually, sign out of KUON, run `./uninstall` from the checkout matching the installed version, then run `./install` from a clean [1.1.0 checkout](https://github.com/mays1r/KUON/tree/v1.1.0). Keep the shared session registration.

## Removal

From another desktop, run `./uninstall --check` to review the plan, then `./uninstall`. To remove the shared SDDM entry too, first use `./uninstall --unregister-session` if no other user needs it. Profiles, imported pictures, backup directories, unrelated files and system packages are preserved.
