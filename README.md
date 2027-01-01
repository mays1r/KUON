<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>1.1.0 &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

KUON is a Wayland desktop for Arch Linux and CachyOS built with Niri and Quickshell.

**Updating from 1.0.1?** Open **Win+I → Updates → Check → Update** and sign back in. Your current profile, wallpaper and shortcuts stay in place. Use **Win+Shift+Space** for floating windows.

[![KUON settings and desktop](docs/screenshots/settings.png)](docs/screenshots/settings.png)

| [Clipboard](docs/CONTROLS.md#kuon-clipboard) | [Profile & backups](docs/SETUP.md#profile-backups) | [Capture](docs/SETUP.md#daily-workflow) |
| --- | --- | --- |
| [![Session clipboard](docs/screenshots/clipboard.png)](docs/screenshots/clipboard.png) | [![Local snapshots](docs/screenshots/profile.png)](docs/screenshots/profile.png) | [![Pen and oval in Capture](docs/screenshots/markup.png)](docs/screenshots/markup.png) |
| **Win+V** opens opt-in text history. Pin, search and copy up to 50 entries per session. | Save a ZIP offline or manually transfer settings to your own private GitHub repo. [Review changes](docs/screenshots/profile-review.png) before restoring. | **Print** or **Win+Shift+S** selects a region. Draw, circle, label, copy or save a PNG. |

**Win+A** opens Start, **Win+E** opens Files, **Win+Space** searches and **Win+I** opens Settings. Click [kitty.exe](docs/screenshots/cat.png) for CPU load or hover over [Nimb](docs/screenshots/nimb.png) for media and monitors.

## Try and install

Run as your regular user in another desktop.

```sh
git clone --depth 1 --branch v1.1.0 https://github.com/mays1r/KUON.git KUON-1.1.0
cd KUON-1.1.0
./install --check && ./preview
```

Use **Alt** instead of Win in preview. Exit with **Start → Power → Exit preview**. Preview changes are temporary.

```sh
./install
./install --register-session
```

Skip the second command if KUON is already registered in SDDM. Sign out and choose **KUON**.

[Release v1.1.0](https://github.com/mays1r/KUON/releases/tag/v1.1.0) · [Setup and rollback](docs/SETUP.md) · [Управление](docs/CONTROLS.md) · [Checks and limitations](docs/VALIDATION.md) · [Plugin API](docs/PLUGINS.md) · [Artwork](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
