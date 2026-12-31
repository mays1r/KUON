<p align="center"><img src="kuon/shell/assets/mark.svg" width="82" alt="KUON"></p>
<h1 align="center">KUON 久遠</h1>
<p align="center"><strong>0.2.2 &nbsp;·&nbsp; PERSONAL PROFILE &nbsp;·&nbsp; BLACK ARCHIVE / 異端</strong></p>

KUON is a Wayland desktop for Arch Linux and CachyOS built with Niri and Quickshell.
Use **Win+A** for quick actions, **Win+Space** for search and **Win+S** or **Win+I** for Settings. A saved action on Win+S keeps its shortcut.

**Updating from 0.2.1?** Open **Win+I → Updates → Check → Update**, then sign out and back in. Your current preferences and Win choice stay in place.

## Personal Profile

New profiles start with compact quick actions and a row of icons for the current workspace and those with windows. **Win+1…9** still goes straight to a workspace. Hover over an icon to see its number. For the same view on an existing profile, choose **Personalization → Taskbar → Icons** and turn **Show all** off.

[![Workspace 4 active, windows on 1 and 2](docs/screenshots/workspaces.png)](docs/screenshots/workspaces.png)

Open **Updates → About → Backups** to save your KUON settings, shortcuts and imported wallpapers. You can export a portable ZIP, inspect it and import it without changing your profile. Restoring requires confirmation and creates a recovery copy. [Backups](docs/SETUP.md#profile-backups) work offline and are unencrypted.

[![Profile backups in Settings](docs/screenshots/backups.png)](docs/screenshots/backups.png)

## The Win key

In **Windows & workspaces → Shortcuts**, choose how Win works. Niri handles a single tap natively where supported.
The optional read-only evdev helper adds [hold for shortcuts](docs/screenshots/win-hold.png) after 400 ms and provides tap on Niri 26.04. On older Niri builds, the [first login prompt](docs/screenshots/win-offer.png) offers to enable it. It stays off until you opt in and is unavailable in preview.
Without device access use **Win+A** and **Win+F1**. KUON never changes input permissions.

## Try and install

From your existing desktop, run as your regular user.

```sh
git clone --depth 1 --branch v0.2.2 https://github.com/mays1r/KUON.git KUON-0.2.2
cd KUON-0.2.2
./install --check && ./preview
```

In preview use **Alt+A**, **Alt+Space** and **Alt+S**. Type in Start to search or choose **All applications** for pins and the catalog. **Personalization → Start** also offers the expanded menu.
Close the preview with **Start → Power → Exit preview** before installing.

```sh
./install
./install --register-session
```

Skip the second command if KUON is already registered in SDDM. Sign out and choose **KUON** at login.

[Release v0.2.2](https://github.com/mays1r/KUON/releases/tag/v0.2.2) · [Setup and rollback](docs/SETUP.md) · [Сочетания](docs/CONTROLS.md) · [Checks and limitations](docs/VALIDATION.md) · [Artwork](docs/ASSETS.md) · [Changelog](CHANGELOG.md)
