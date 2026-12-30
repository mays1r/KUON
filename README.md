<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>0.1.2 &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

A Wayland desktop session for Arch Linux and CachyOS, built with Niri and Quickshell.
Hover at the top centre for media controls, use the bottom panel for windows and press **Win+F1** for shortcuts.

[![Start and the taskbar against a forest in fog](docs/screenshots/start.png)](docs/screenshots/start.png)

[![Nimb controlling mpv above the Toronto skyline](docs/screenshots/nimb.png)](docs/screenshots/nimb.png)

[![Searching for Foot over a mountain ridge at dusk](docs/screenshots/search.png)](docs/screenshots/search.png)

[Shortcuts](docs/screenshots/controls.png) · [Appearance](docs/screenshots/settings.png) · [Arch session](docs/screenshots/arch-session.png) · [Releases](https://github.com/mays1r/KUON/releases)

## Try and install

From an existing desktop, run as your regular user.

```sh
git clone --branch v0.1.2 https://github.com/mays1r/KUON.git
cd KUON
./install --check
./preview
```

In preview use **Alt+A** for Start and **Alt+I** for Settings. Exit the preview before installing.

```sh
./install
./install --register-session
```

The second command registers the shared **KUON** entry in SDDM. Skip it if already registered. Sign out and select **KUON** at login.

[Setup and updates](docs/SETUP.md) · [Сочетания](docs/CONTROLS.md) · [Tests and limitations](docs/VALIDATION.md) · [Artwork](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
