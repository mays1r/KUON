# Setting up KUON 0.2.1

KUON runs as a separate Wayland session on Arch Linux or CachyOS. It also offers a disposable preview from your current desktop.

## Upgrading from 0.2.0

Open **Win+I → Updates → Check → Update** in KUON. Sign out and back in to load the new shell. Your current shortcuts, applications, wallpaper, input preferences and shared SDDM entry stay in place.

## Upgrading from RC1

RC1 and the final release both report `0.2.1`. The graphical updater only offers higher versions. If you installed RC1, sign out of KUON and run the following as your regular user from another session. Use a fresh directory.

```sh
git clone --depth 1 --branch v0.2.1 https://github.com/mays1r/KUON.git KUON-0.2.1
cd KUON-0.2.1
./install --check && ./install
```

The installer compares file hashes and keeps your profile. Leave the existing session registration in place. Sign back into KUON. If you only ran RC1 in preview, follow the instructions for your installed version.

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

The evdev helper is off by default and unavailable in preview. It requires existing read access to keyboard devices on the active seat and a local, unlocked KUON session verified by logind. It opens devices read-only, never grabs input, records or forwards keystrokes, and sends only fixed UI actions and status to the shell. Locking, switching sessions, focusing a fullscreen window, turning the setting off or exiting the shell closes the input handles. KUON never changes groups or device permissions. If access is unavailable, use **Win+A** or the KUON button.

See [Сочетания клавиш](CONTROLS.md) for the full mapping.

## Preferences

Press **Win+S** or **Win+I** to open Home. A saved custom binding on S takes priority. Home has wallpaper, accent and size controls plus shortcuts into the eight-category settings centre. Type a setting name in English or Russian. Use ↑ and ↓ to select a search result, Enter to open it and Ctrl+F to search again. Ctrl+Q and Ctrl+E switch tabs. Tab and Shift+Tab move focus. A focused slider uses the arrow keys. Escape dismisses the current dialog or view.

- **System** lists connected displays and available modes. Confirm the result within 15 seconds or KUON will restore the previous settings. Only confirmed choices enter `outputs.json`. Select audio devices and power profiles where available.
- **Devices** keeps separate mouse and touchpad settings, keyboard layouts and repeat controls. Preview installed Xcursor themes before applying. Some applications cache cursors until the next login.
- **Network & Bluetooth** shows devices known to the system. Bluetooth scanning ends when you leave the page or after 25 seconds.
- **Personalization** selects the accent, element size, panel density, task labels, empty workspaces, accent line, clock format, date, Start layout and language. Choose a background, dimming and scaling mode or import a JPEG or PNG up to 32 MiB, 40 megapixels and 12,000 pixels per side. KUON keeps its own copy.
- **Windows & workspaces** configures layout, focus, motion and selected shortcuts. Niri validates generated files in KUON’s session directory. Interface and window motion can be changed independently. Nimb keeps its original timing.
- **Applications** manages pins, KUON launch defaults and KUON-only startup. It leaves XDG associations alone.
- **Accessibility** shares size and motion settings with the other pages.
- **Updates** includes version information, hardware details and the updater.

Your profile stays in `~/.config/kuon/`. The formats of `settings.json`, `personal.json`, `desktop.json` and imported files in `wallpapers/` are unchanged from 0.2.0. Changes to panel and menu options use `interface.json`. The Win preference is stored separately in `win.json`. Both are optional, survive rollback and are ignored by 0.2.0.

## Updating and restoring

In an installed session, open **Settings → Updates → Check**. The check contacts the [official repository](https://github.com/mays1r/KUON) on demand. It shows the latest stable version, abbreviated commit ID and release notes. Select **Update** to install a newer verified release. Preview can only check.

The updater resolves a stable `vX.Y.Z` tag to a full commit ID and requires a successful main-branch push run of the Arch workflow for that commit. At installation it repeats the pin check. It retrieves the archive and manifest by that ID from GitHub over HTTPS. It checks the archive prefix, commit comment, paths, entry types, version, file list and SHA-256 digests before installation. The currently running installer handles staging and backups. No installer script from the download runs. The trust boundary is the official GitHub repository and its CI. There is no separate offline signing key.

Installation stops on a changed release, unsafe paths, modified managed files, insufficient space or missing dependencies. Check the reported cause before retrying. A failed file replacement restores the previous files. On success the current session keeps its own copy in the runtime directory. Sign out and back in when ready.

**Restore** asks for confirmation and uses the latest eligible backup under `~/.local/share/.kuon-backups/`. It verifies the backup and unchanged installed files offline. If you need to restore manually, sign out of KUON, run `./uninstall` from the checkout matching the installed version, then run `./install` from a clean [0.2.0 checkout](https://github.com/mays1r/KUON/tree/v0.2.0). Keep the shared session registration.

## Removal

From another desktop, run `./uninstall --check` to review the plan, then `./uninstall`. To remove the shared SDDM entry too, first use `./uninstall --unregister-session` if no other user needs it. Profiles, imported pictures, backup directories, unrelated files and system packages are preserved.
