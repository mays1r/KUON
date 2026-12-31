<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>1.0.0 &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

KUON is a Wayland desktop for Arch Linux and CachyOS built with Niri and Quickshell.
Use **Win+A** for quick actions, **Win+Space** for search and **Win+S** or **Win+I** for Settings. A saved action on Win+S keeps its shortcut.

**Updating from 0.3.0?** Open **Win+I → Updates → Check → Update**, then sign out and back in. Your profile stays in place.

[![KUON Settings with a live overview, quick links and appearance controls](docs/screenshots/settings.png)](docs/screenshots/settings.png)

Click [kitty.exe](docs/screenshots/cat.png) on the taskbar to see CPU load. The cat sleeps, walks, runs or jumps as load rises. Hover over [Nimb](docs/screenshots/nimb.png) at the top for media, system and network details. Adjust the [taskbar height](docs/screenshots/taskbar-options.png) in **Personalization** and move or disable the [plugins](docs/screenshots/plugins.png) in **Settings**.

## Try and install

From your existing desktop, run as your regular user.

```sh
git clone --depth 1 --branch v1.0.0 https://github.com/mays1r/KUON.git KUON-1.0.0
cd KUON-1.0.0
./install --check && ./preview
```

In preview use **Alt+A**, **Alt+Space** and **Alt+S**. Changes in preview are temporary.
Close the preview with **Start → Power → Exit preview** before installing.

```sh
./install
./install --register-session
```

Skip the second command if KUON is already registered in SDDM. Sign out and choose **KUON** at login.

[Release v1.0.0](https://github.com/mays1r/KUON/releases/tag/v1.0.0) · [Setup, Win key and rollback](docs/SETUP.md) · [Сочетания](docs/CONTROLS.md) · [Checks and limitations](docs/VALIDATION.md) · [Plugin API](docs/PLUGINS.md) · [Artwork](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
