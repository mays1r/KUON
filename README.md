<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>1.2.0 &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

KUON is a Wayland desktop for Arch Linux and CachyOS built with Niri and Quickshell. [Black Archive](docs/screenshots/settings.png) remains the default. Try a different palette under **Win+I → Personalization → Appearance**. The shell changes as you edit. Apply to keep it or leave the page to cancel.

[![Live Dark Claret preview in KUON Settings](docs/screenshots/dark-claret.png)](docs/screenshots/dark-claret.png)

| [Themes & Profile](docs/CONTROLS.md#темы-и-обои) | [KUON cursors](docs/CURSORS.md) | [Wallpapers](docs/SETUP.md#personalization) |
| --- | --- | --- |
| [![Review one theme](docs/screenshots/theme-review.png)](docs/screenshots/theme-review.png) | [![Archive cursors at 48 px](docs/screenshots/cursors-archive.png)](docs/screenshots/cursors-archive.png) | [![Shared and display-specific wallpapers](docs/screenshots/wall-gallery.png)](docs/screenshots/wall-gallery.png) |
| Save a look and share just one theme as a ZIP. | Choose a colour and size. Your existing cursor stays selected until you apply. | Import a file or folder, preview full screen and set each display separately. |

**Updating from 1.1.0?** Open **Win+I → Updates → Check → Update** and sign back in. Keep your profile, wallpaper and shortcuts. The [CPU temperature plugin](docs/screenshots/sensors-120.png) is disabled by default.

**Win+A** opens Start, **Win+E** opens Files, **Win+Space** searches, **Win+V** opens [Clipboard](docs/CONTROLS.md#kuon-clipboard) and **Print** opens [Capture](docs/SETUP.md#daily-workflow).

## Try and install

Run as your regular user in another desktop.

```sh
git clone --depth 1 --branch v1.2.0 https://github.com/mays1r/KUON.git KUON-1.2.0
cd KUON-1.2.0
./install --check && ./preview
```

Use **Alt** instead of Win in preview. Exit with **Start → Power → Exit preview**. Preview changes are temporary.

```sh
./install
./install --register-session
```

Skip the second command if KUON is already registered in SDDM. Sign out and choose **KUON**.

[Release v1.2.0](https://github.com/mays1r/KUON/releases/tag/v1.2.0) · [Setup and rollback](docs/SETUP.md) · [Управление](docs/CONTROLS.md) · [Measurements](docs/VALIDATION.md) · [Plugin API](docs/PLUGINS.md) · [Artwork](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
