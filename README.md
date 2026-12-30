<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>0.2.0 &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

A Wayland desktop for Arch Linux and CachyOS, built with Niri and Quickshell.
Open **Start** with **Win+A**, search with **Win+Space** and find a setting with **Win+I**.
Click a taskbar indicator for quick controls or hover at the top centre for Nimb.

[![Compact Start with pinned applications and the KUON taskbar](docs/screenshots/start.png)](docs/screenshots/start.png)

[![The KUON settings centre with the wallpaper picker](docs/screenshots/settings.png)](docs/screenshots/settings.png)

[![NetworkManager connection in the taskbar menu](docs/screenshots/panel.png)](docs/screenshots/panel.png)

**Already on 0.1.2?** Open **Settings → Updates → Check → Update**, then sign out and back in.

[Release v0.2.0](https://github.com/mays1r/KUON/releases/tag/v0.2.0) · [All releases](https://github.com/mays1r/KUON/releases) · [Setup and rollback](docs/SETUP.md)

## Try and install

From an existing desktop, run as your regular user.

```sh
git clone --branch v0.2.0 https://github.com/mays1r/KUON.git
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
