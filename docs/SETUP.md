# Setting up KUON 0.1.2

KUON is a Wayland login session and a disposable preview for an existing Arch Linux or CachyOS installation. It runs Niri, Quickshell and Foot. You can continue using your previous desktop.

## Moving from 0.1.1

Save your work and sign in to your other desktop before replacing 0.1.1. That version loads the shell directly from its install directory. Use a clean KUON checkout and run as your usual user.

```sh
git fetch origin tag v0.1.2
git switch --detach v0.1.2
./install --check
./preview
```

Close the preview using **Start → Power → Exit preview** and confirm. Install the user files.

```sh
./install
```

Log out and select **KUON** at sign-in. Reuse the existing SDDM registration. The first upgrade is manual because the settings updater ships with 0.1.2. The checkout stays on the exact tag.

## First install and packages

Follow the [quick start](../README.md). `./install --check` checks the source manifest, destination, profile, Niri parser, Foot and Python dependencies. It prints the proposed changes, available graphics devices and actual shortcut mode without writing user files. It cannot identify the active GPU from device names alone.

If a required Arch package is missing, `./install --deps` displays a separate `pacman -S --needed` command for review. It requires `YES` and sudo. The GUI never invokes this command. After installing the required packages, run the check again. Use distribution runtimes with Niri 26.04+, Quickshell 0.3.2+ and Foot 1.23+. GdkPixbuf and libXcursor provide local image validation and cursor previews.

- PipeWire and WirePlumber supply audio. An MPRIS player supplies its own transport controls.
- NetworkManager reports connectivity. UPower provides battery details. Brightness requires a compatible backlight and `brightnessctl`.
- Noto Sans, Noto Sans CJK and an installed monospace font supply the intended typography. X11 applications may need `xwayland-satellite`.
- Notifications and locking rely on external services. KUON does not start a second notification server or configure automatic screen locking. See the [sleep and hardware limitations](VALIDATION.md).

`./install` updates only your copy under `~/.local/share/kuon`. `./install --register-session` registers the shared entry for an existing SDDM after confirmation. It manages `/usr/local/libexec/kuon-session` and `/usr/share/wayland-sessions/kuon.desktop`. Each user needs their own installation. Your default session, SDDM theme, GTK settings, AngelOS and normal Niri configuration stay unchanged.

## Preview and controls

`./preview` runs nested inside an existing Wayland or X11 desktop. It creates a private runtime directory, D-Bus session and profile, with physical brightness, power operations and release installation disabled. Imported files in this mode disappear with the temporary profile. Applications you launch run as your user and can still access your home directory. Your host desktop may intercept some shortcuts.

| Action | Login | Preview |
| --- | --- | --- |
| Start | Win alone on eligible builds, Win+A or KUON | Alt+A or KUON |
| Search / default browser | Win+Space / Win+B | Alt+Space / Alt+B |
| Settings / shortcut help | Win+I / Win+F1 | Alt+I / Alt+F1 |
| Nimb | Win+N or hover at the top centre | Alt+N or hover |
| Terminal | Win+T or Win+Enter | Alt+T or Alt+Enter |
| Overview | Win+Tab or Win+W | Alt+W |
| Next / previous window | Alt+Tab / Alt+Shift+Tab | Alt+Tab / Alt+Shift+Tab |
| Switch keyboard layout | Alt+Shift when available, Win+Ctrl+Space | Alt+Shift when available, Alt+Ctrl+Space |

See [Сочетания клавиш](CONTROLS.md) for the full mapping and changes since 0.1.1.

## Preferences

Open **Settings** and use the sidebar or ← and →. Tab moves between controls. A focused slider uses the arrow keys. Escape closes the current view.

- **General** selects the shell language. It leaves your keyboard layout and system locale alone.
- **Appearance** selects a photograph, the grid, or a local image. **Import** opens a local picker. Use ↑ and ↓, Enter and Backspace, then **Copy and apply**. Use a local PNG or JPEG up to 32 MiB, 40 megapixels and 12,000 pixels on either side. The image fills the screen without stretching. Replacing the original file later leaves KUON’s copy intact. **Animations** controls both Quickshell and Niri. New profiles start with motion enabled.
- **Mouse** changes speed and switches between adaptive and flat acceleration. A separate touchpad selector appears when udev identifies a touchpad. Pointer feel must be checked at login, as the preview runs inside the host desktop.
- **Cursor** reads installed Xcursor themes with an available pointer image. Select a theme, check its preview, adjust the size and choose **Apply**. Restore removes only the selected KUON override. Applications that cache cursor settings, including the running shell, may need a new login.

The original `~/.config/kuon/settings.json` remains readable by 0.1.1. It retains language, favourites, motion and the legacy wallpaper. Device overrides and the new wallpaper choice are stored in `~/.config/kuon/personal.json`. Imported files live under `~/.config/kuon/wallpapers/`. The old wallpaper remains selected until you choose a new one. A rollback to 0.1.1 uses the legacy choice and leaves the newer preferences on disk.

## Updating and restoring

In an installed 0.1.2 session, open **Settings → Updates → Check**. The check contacts the [official repository](https://github.com/mays1r/KUON) on demand. It shows the latest stable version, abbreviated commit ID and release notes. Select **Update** to install a newer verified release. Preview can only check.

The updater resolves a stable `vX.Y.Z` tag to a full commit ID and requires a successful main-branch push run of the Arch workflow for that commit. At installation it repeats the pin check. It retrieves the archive and manifest by that ID from GitHub over HTTPS. It checks the archive prefix, commit comment, paths, entry types, version, file list and SHA-256 digests before installation. The currently running installer handles staging and backups. No installer script from the download runs. The trust boundary is the official GitHub repository and its CI. There is no separate offline signing key.

Installation stops on a changed release, unsafe paths, modified managed files, insufficient space or missing dependencies. Check the reported cause before retrying. A failed file replacement restores the previous files. On success the current session keeps its own copy in the runtime directory. Sign out and back in when ready.

**Restore** asks for confirmation and uses the latest eligible backup under `~/.local/share/.kuon-backups/`. It verifies the backup and unchanged installed files offline. If you need to restore manually, sign out of KUON, run `./uninstall` from the checkout matching the installed version, then run `./install` from a clean [0.1.1 checkout](https://github.com/mays1r/KUON/tree/v0.1.1). Keep the shared session registration.

## Removal

From another desktop, run `./uninstall --check` to review the plan, then `./uninstall`. To remove the shared SDDM entry too, first use `./uninstall --unregister-session` if no other user needs it. Profiles, imported pictures, backup directories, unrelated files and system packages are preserved.
