<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>0.3.0 &nbsp;·&nbsp; EXTENSIONS &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

KUON is a Wayland desktop for Arch Linux and CachyOS built with Niri and Quickshell.
Use **Win+A** for quick actions, **Win+Space** for search and **Win+S** or **Win+I** for Settings. A saved action on Win+S keeps its shortcut.

**Updating from 0.2.3?** Open **Win+I → Updates → Check → Update**, then sign out and back in. Your profile stays in place.

## Extensions

Open **Settings → Plugins** to enable [System Monitor](docs/screenshots/system-monitor.png) for CPU and RAM or [Network Monitor](docs/screenshots/network-monitor.png) for download and upload rates. Both start off. Choose a side, order, units and refresh interval. Click a reading for details.

[![Built-in plugins in KUON Settings](docs/screenshots/plugins.png)](docs/screenshots/plugins.png)

Only bundled plugins run. Their settings travel with [local profile backups](docs/SETUP.md#profile-backups). See the [plugin API](docs/PLUGINS.md) and [resource comparison](docs/VALIDATION.md).

## Try and install

From your existing desktop, run as your regular user.

```sh
git clone --depth 1 --branch v0.3.0 https://github.com/mays1r/KUON.git KUON-0.3.0
cd KUON-0.3.0
./install --check && ./preview
```

In preview use **Alt+A**, **Alt+Space** and **Alt+S**. Changes in preview are temporary.
Close the preview with **Start → Power → Exit preview** before installing.

```sh
./install
./install --register-session
```

Skip the second command if KUON is already registered in SDDM. Sign out and choose **KUON** at login.

[Release v0.3.0](https://github.com/mays1r/KUON/releases/tag/v0.3.0) · [Setup, Win key and rollback](docs/SETUP.md) · [Сочетания](docs/CONTROLS.md) · [Checks and limitations](docs/VALIDATION.md) · [Artwork](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
