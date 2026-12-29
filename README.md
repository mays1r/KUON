# KUON 久遠

**0.1.0 · BLACK ARCHIVE / 異端**

A Wayland session for CachyOS and Arch Linux, built with Niri and one Quickshell process. It has a 42 px bottom panel, workspace and window controls, an application menu, separate search, the Nimb media island and four settings pages.

[![KUON Start menu on the Black Archive desktop](docs/screenshots/start.png)](docs/screenshots/start.png)

[Desktop](docs/screenshots/desktop.png) · [Search](docs/screenshots/search.png) · [Nimb](docs/screenshots/nimb.png) · [Settings](docs/screenshots/settings.png) · [Arch login session](docs/screenshots/arch-session.png) · [Tiled windows](docs/screenshots/arch-two-windows.png)

## Try it first

Run as your regular desktop user. The tested versions are Niri 26.04, Quickshell 0.3.2, Qt 6.12 and Foot 1.29.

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

The nested session uses **Alt** in place of **Win**. Click KUON or press **Alt+A** to open Start. Exit via **Start → Power → Exit preview** and confirm. The preview uses a temporary profile, runtime directory and session bus. It disables physical brightness and power actions. Apps you launch still run as your user and can access your files.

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
| Win+A | Open Start. Use arrows, Tab, Enter and Escape. Click a star to pin or unpin an app. |
| Win+Space | Search applications. Type a name, use ↑ or ↓ and press Enter. |
| Win+I | Settings. Use ← or → to change pages. |
| Win+N | Nimb. You can also hover or click the centre of the panel. |
| Win+Enter | Open Foot |
| Win+arrows / Win+Ctrl+arrows | Focus / move windows |
| Win+1…9 / Win+Ctrl+1…9 | Switch workspace / send column |
| Win+R / Win+Backslash | Cycle widths / set 50% |
| Win+O / Win+V / Win+Shift+F | Overview / floating / fullscreen |
| Win+Shift+Space | Switch US and Russian keyboard layouts |
| Win+Q / Win+Shift+E | Close a window / request logout |

**Bare Win is unbound.** The tested Niri build could not reliably distinguish a modifier tap on release from a chord. Use **Win+A** or the KUON button. All bindings are listed in **Settings → Controls**.

PipeWire and WirePlumber provide sound, MPRIS players provide media controls, NetworkManager provides network status and UPower provides battery information. Brightness requires a supported backlight and `brightnessctl`. Noto Sans and Noto Sans CJK provide the intended typography. X11 apps in the login session may require `xwayland-satellite`.

## Update or remove

Run `./install --check` and `./install` from a verified checkout to update. KUON manages `~/.local/share/kuon` using a versioned file manifest. It backs up changed managed files in `~/.local/share/.kuon-backups` and rolls back failed writes. Locally modified managed files stop the operation.

Log out of KUON before removing it. Run the first command only if no other account needs the shared login entry.

```sh
./uninstall --unregister-session
./uninstall
```

The shared files are `/usr/local/libexec/kuon-session` and `/usr/share/wayland-sessions/kuon.desktop`. Uninstall keeps `~/.config/kuon/settings.json`, backups, other files and system packages.

[Validation and laptop checklist](docs/VALIDATION.md) · [Artwork and licenses](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
