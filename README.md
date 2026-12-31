<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>0.2.1 &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

KUON is a Wayland desktop for Arch Linux and CachyOS built with Niri and Quickshell.
Use **Win+A** for quick actions, **Win+Space** for search and **Win+S** or **Win+I** for Settings. A saved action on Win+S keeps its shortcut.

**From 0.2.0**, open **Win+I → Updates → Check → Update**, then sign out and back in.
**Already installed RC1?** Both builds report 0.2.1. Follow the [same-version installation steps](docs/SETUP.md#upgrading-from-rc1).

[![Quick actions in Start](docs/screenshots/start.png)](docs/screenshots/start.png)

## The Win key

In **Windows & workspaces → Shortcuts**, choose how Win works. Niri handles a single tap natively where supported.
The optional read-only evdev helper adds [hold for shortcuts](docs/screenshots/win-hold.png) after 400 ms and provides tap on Niri 26.04. It is disabled by default and unavailable in preview.
Without device access use **Win+A** and **Win+F1**. KUON never changes input permissions.

[![Win and shortcut settings](docs/screenshots/shortcuts.png)](docs/screenshots/shortcuts.png)

## Try and install

From your existing desktop, run as your regular user.

```sh
git clone --depth 1 --branch v0.2.1 https://github.com/mays1r/KUON.git KUON-0.2.1
cd KUON-0.2.1
./install --check && ./preview
```

In preview use **Alt+A**, **Alt+Space** and **Alt+S**. Type in Start to search or choose **All applications** for pins and the catalog. **Personalization → Start** also offers the expanded menu.
Close the preview with **Start → Power → Exit preview** before installing.

```sh
./install
./install --register-session
```

Skip the second command if KUON is already registered in SDDM. Sign out and choose **KUON** at login.

[Release v0.2.1](https://github.com/mays1r/KUON/releases/tag/v0.2.1) · [Setup and rollback](docs/SETUP.md) · [Сочетания](docs/CONTROLS.md) · [Checks and limitations](docs/VALIDATION.md) · [Artwork](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
