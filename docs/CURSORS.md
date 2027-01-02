# KUON — Black Archive

Open **Win+I → Devices → Cursor**. Select Archive, Pearl, Frost or a locally installed system theme. Change the size independently. Compare the seven [samples on both backgrounds](screenshots/cursors-archive.png) before choosing **Apply**. To switch back, choose the earlier pack under System or reset to the Niri default.

| Pack | Fill | Keyline | Accent |
| --- | --- | --- | --- |
| KUON-Archive | `#111013` | `#e9dfd6` | `#e89ab1` |
| KUON-Pearl | `#f9f0e6` | `#161116` | `#a3375a` |
| KUON-Frost | `#101f30` | `#edf9ff` | `#68d6ff` |

## Scope and fallback

- The profile keeps a name and a size. The existing choice survives upgrades. A full local Profile ZIP includes it.
- Applying generates an Xcursor theme in the private KUON runtime directory. KUON validates a session-local Niri configuration and reloads it. The same theme is rebuilt at the next KUON login.
- KUON prepends a private search path for its process tree. It leaves the global cursor default, user icon directories, toolkit preferences, SDDM and other desktops alone. Clients with cached cursors may need a restart or a new login. Sandboxed apps and programs with their own cursors can override the theme.
- Rendering needs librsvg, Cairo and GObject. The sample reader uses libXcursor. An unavailable renderer at login falls back to the compositor default and keeps the saved selection. Preview uses a temporary profile.

## Artwork and format

The [37 SVG sources](../kuon/shell/cursors/) use a 32 × 32 viewBox. Each file carries its own `data-hotspot="x y"`. The [renderer and alias map](../kuon/lib/cursors.py) scale each coordinate to the nearest pixel. Wait and progress have eight 90 ms frames. Directions, edge and corner resizing, text, links, drag operations, grab, precision, help and zoom each have distinct shapes.

Sizes in settings are 16, 20, 24, 28, 32, 36, 40, 48, 56 and 64 px. The theme also provides 72, 80, 96, 112 and 128 px images for clients requesting larger buffers. Applications and the compositor select the closest frame for an output scale. Previews decode actual Xcursor images.

The updater distributes only the verified sources. Alternative X11 and Wayland names are local hard links inside the temporary tree. [Tests](../tests/test_cursors.py) read back every shape, size, hotspot and animation through libXcursor. See [the validation record](VALIDATION.md) for tested Qt, GTK and XWayland combinations.

## License

The vector files in `kuon/shell/cursors/` and their renderer in `kuon/lib/cursors.py` are offered under the Zero-Clause BSD license (SPDX `0BSD`).

```
Copyright (c) 2027 KUON contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY
SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER
RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT,
NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE
USE OR PERFORMANCE OF THIS SOFTWARE.
```
