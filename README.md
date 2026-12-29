# KUON 久遠

**0.1.1 · FLUID CONTROL · BLACK ARCHIVE / 異端**

A Wayland session for CachyOS and Arch Linux, built with Niri and one Quickshell process. Nimb sits at the top centre of the screen. The 42 px bottom panel handles workspaces and windows. Start, application search and the four settings pages open separately.

[![KUON Nimb on the Black Archive desktop](docs/screenshots/nimb.png)](docs/screenshots/nimb.png)

[Desktop](docs/screenshots/desktop.png) · [Search](docs/screenshots/search.png) · [Start](docs/screenshots/start.png) · [Controls](docs/screenshots/controls.png) · [Settings](docs/screenshots/settings.png) · [Arch login session](docs/screenshots/arch-session.png) · [Tiled windows](docs/screenshots/arch-two-windows.png)

## Try it first

Run as your regular desktop user. Tested with Arch Niri 26.04, Quickshell 0.3.2, Qt 6.12 and Foot 1.29. The keyboard tests also ran on an isolated upstream Niri 26.12 build.

```sh
git clone https://github.com/mays1r/KUON.git
cd KUON
./install --check
```

The check reads the release inventory, destination, profile, tool versions and configs. It prints the package list and installation plan without writing files. If packages are missing, run `./install --deps`, review the pacman command, type `YES` and repeat the check. It uses `pacman -S --needed` without a system upgrade.

From an existing desktop, run

```sh
./preview
```

In preview, **Alt** is Mod. Use **Alt+O** for overview. **Alt+Tab** stays with Niri’s window switcher. The host desktop can intercept shortcuts before they reach the preview. Click KUON or press **Alt+A** to open Start. Exit via **Start → Power → Exit preview** and confirm. The preview uses a temporary profile, runtime directory and session bus. It disables physical brightness and power actions. Apps you launch still run as your user and can access your files.

## Install and sign in

```sh
./install
./install --register-session
```

The first command installs only your copy. The second registers **KUON** with an existing SDDM installation after `YES` and sudo confirmation. Log out, choose **KUON** in the session menu and sign in. Each account that uses the shared entry needs its own installation.

KUON leaves AngelOS, your normal Niri config, the SDDM theme and the configured default session alone. To switch back, log out and choose your previous session.

For a virtual machine, enable 3D acceleration before testing the login session. The tested Niri build rejected a software-only EGL device. The nested preview also works with CPU rendering.

## Keys

| Login shortcut | Action |
| --- | --- |
| Win alone when supported, Win+A or KUON | Open Start. Use arrows, Tab, Enter and Escape. Click a star to pin or unpin an app. |
| Win+Space | Search applications. Type a name, use ↑ or ↓ and press Enter. |
| Win+I | Settings. Use ← or → to change pages. |
| Win+N | Nimb. Hover or click the top centre of the screen. Escape closes it. |
| Win+Enter | Open Foot |
| Win+arrows / Win+Ctrl+arrows | Focus / move windows |
| Win+1…9 / Win+Ctrl+1…9 | Switch workspace / send column |
| Win+R / Win+Backslash | Cycle widths / set 50% |
| Win+Tab or Win+O | Overview |
| Win+Ctrl+Tab | Previous workspace |
| Alt+Tab / Alt+Shift+Tab | Native Niri switcher, forward / reverse |
| Win+V / Win+Shift+F | Floating / fullscreen |
| Alt+Shift or Win+Shift+Space | Switch US and Russian keyboard layouts |
| Win+Q / Win+Shift+E | Close a window / request logout |

**Check Win support with `./install --check`.** KUON tests the selected Niri executable with release-only bindings. On a compatible build, release Win alone to open Start. Arch Niri 26.04-2 uses Win+A or the KUON button. KUON uses the compositor directly without installing a keyboard listener or requesting extra permissions.

Alt+Shift switches on release using Niri or libxkbcommon 1.11+. Without either capability use Win+Shift+Space. **Settings → Controls** shows the active bindings and the status of Win. See the [shortcut comparison with 0.1.0](docs/CONTROLS.md) and [XKB compatibility notes](docs/VALIDATION.md#xkb-742).

PipeWire and WirePlumber provide sound, MPRIS players provide media controls, NetworkManager provides network status and UPower provides battery information. Brightness requires a supported backlight and `brightnessctl`. Noto Sans and Noto Sans CJK provide the intended typography. X11 apps in the login session may require `xwayland-satellite`.

## Update or remove

From your existing 0.1.0 checkout, log out of KUON and run

```sh
git fetch origin tag v0.1.1
git merge --ff-only v0.1.1
./install --check
./preview
```

Exit the preview, run `./install`, then select KUON at sign-in. Existing SDDM registration and profile format remain valid. Language, wallpaper, favorites and animation preferences stay in `~/.config/kuon/settings.json`.

KUON manages `~/.local/share/kuon` using a versioned file manifest. It backs up changed managed files in `~/.local/share/.kuon-backups` and rolls back failed writes. Locally modified managed files stop the operation. To return to 0.1.0 after a completed update, log out of KUON, run `./uninstall` from 0.1.1 and run `./install` in a clean checkout of [v0.1.0](https://github.com/mays1r/KUON/tree/v0.1.0). Keep the shared login entry.

Log out of KUON before removing it. Run the first command only if no other account needs the shared login entry.

```sh
./uninstall --unregister-session
./uninstall
```

The shared files are `/usr/local/libexec/kuon-session` and `/usr/share/wayland-sessions/kuon.desktop`. Uninstall keeps `~/.config/kuon/settings.json`, backups, other files and system packages.

[Validation and laptop checklist](docs/VALIDATION.md) · [Artwork and licenses](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
