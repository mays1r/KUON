# Artwork and licenses

## Photographs in 0.1.2

These three photographs were released under [Creative Commons Zero 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The linked Wikimedia Commons file records document the CC0 dedication for each photograph and the original photographer. All three predate the June 2017 change to the Unsplash licence.

| Wallpaper | Photograph and credit | Source used in KUON |
| --- | --- | --- |
| [Mist](../kuon/shell/assets/mist.jpg) | [Heavy fog above a forest](https://commons.wikimedia.org/?curid=61362767), [Thomas Griesbeck](https://unsplash.com/photos/BS-Uxe8wU5Y), 2016 | Original Commons JPEG, 3936 × 2624 · CC0 |
| [Nightfall](../kuon/shell/assets/city.jpg) | [Toronto night cityscape](https://commons.wikimedia.org/?curid=61726199), [Gleb Kozenko](https://unsplash.com/photos/iAgVs9eoGZg), 2017 | Commons 3840 × 2560 JPEG · CC0 |
| [Ridgeline](../kuon/shell/assets/ridge.jpg) | [Ominous clouds over mountains](https://commons.wikimedia.org/?curid=62218542), [Nathan Anderson](https://unsplash.com/photos/FiP5S6EDr50), 2017 | Commons 3840 × 2563 JPEG · CC0 |

[Wallpaper.qml](../kuon/shell/components/Wallpaper.qml) uses an aspect-preserving crop by default and shades the edges at runtime. User imports keep their own colours. Imports stay local unless the user explicitly includes the current wallpaper in a confirmed private GitHub transfer.

## Project files

| Asset | Origin |
| --- | --- |
| [KUON mark](../kuon/shell/assets/mark.svg) | Original folded K and four-point star drawn for KUON. |
| [Background gradients](../kuon/shell/assets/paper.svg) and [grid](../kuon/shell/components/GridLines.qml) | Static SVG and QML geometry written for this project. |
| [Higan portrait](../kuon/shell/assets/higan.png) | Legacy illustration from 0.1.0, originally generated with OpenAI image generation. Kept for compatibility with profiles that selected Higan. Fresh profiles use Mist. |
| [Workspace blossom](../kuon/shell/assets/sakura.svg) | Original five-petal cherry blossom. KUON tints and turns the active flower. The former eclipse remains in the package for in-place updates. |
| [Taskbar kitten](../kuon/shell/assets/cat.png) | Original pixel artwork. [Source](../tools/kitten.cjs) draws 32 poses in one 288 × 104 atlas at build time. |
| [Settings portrait](../kuon/shell/assets/kitten.jpg) | Original kitten and flower portrait created for KUON with OpenAI image generation. |
| [Interface icons](../kuon/shell/components/Icon.qml) | Original paths on a 24-unit grid. |
| [KUON cursor artwork](../kuon/shell/cursors/) | Original SVG paths, hotspot coordinates and [Xcursor renderer](../kuon/lib/cursors.py). [0BSD license](CURSORS.md#license) for this set and renderer. |
| [Screenshots](screenshots/) | Captures of the running software. Program names, icons and trademarks belong to their respective owners. |

The supplied Black Archive stylesheet and Shikimori screenshot were visual references for the palette, grid, proportions and typography. KUON ships its own components. The reference CSS, site logo and anime images are excluded. No other desktop project's code or assets are bundled.

Outside the explicitly licensed cursor files, the repository owner has not selected a public redistribution license for the original KUON files. No third-party license below is applied to them. Rights in generated material are subject to applicable law and the [OpenAI terms](https://openai.com/policies/terms-of-use/).

## Supplied by the system

KUON loads fonts and application icons at runtime. The checkout contains no font binaries, icon packs, recordings or third-party executables. The Nimb test uses digital silence. The media shown in the screenshots is an actual silent file being played by mpv.

- Noto Sans and Noto Sans CJK use the [SIL Open Font License 1.1](https://openfontlicense.org/open-font-license-official-text/). Monospace text uses the system alias. JetBrains Mono is an optional OFL 1.1 choice.
- Application icons are resolved from the installed desktop entries and icon theme. Their individual upstream licenses apply.
- The tested Arch packages declare [Niri](https://github.com/niri-wm/niri) under GPL-3.0-or-later, [Quickshell](https://quickshell.org/) under LGPL-3.0-only, [Foot](https://codeberg.org/dnkl/foot) under MIT and [SDDM](https://github.com/sddm/sddm) under GPL-2.0-or-later.
- Qt 6 components are available under their [applicable Qt licenses](https://www.qt.io/licensing/), including LGPL-3.0 and GPL-3.0 options for the modules used here. See `pacman -Qi` and `/usr/share/licenses` for installed package details.
