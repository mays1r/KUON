# Artwork and licenses

## Project files

| Asset | Origin |
| --- | --- |
| [KUON mark](../kuon/shell/assets/mark.svg) | Original vector drawing for KUON. |
| [Background gradients](../kuon/shell/assets/paper.svg) and [grid](../kuon/shell/components/GridLines.qml) | Static SVG and QML geometry written for this project. |
| [Higan portrait](../kuon/shell/assets/higan.png) | Original illustration generated for this project with OpenAI image generation. KUON positions the transparent image over its own background. |
| [Interface icons](../kuon/shell/components/Icon.qml) | Original paths on a 24-unit grid. |
| [Screenshots](screenshots/) | Captures of the running software. Program names, icons and trademarks belong to their respective owners. |

The supplied Black Archive stylesheet and Shikimori screenshot were visual references for the palette, grid, proportions and typography. KUON ships its own components. The reference CSS, site logo and anime images are excluded. No other desktop project's code or assets are bundled.

The repository owner has not selected a public redistribution license for the original KUON files. No third-party license below is applied to them. Rights in generated material are subject to applicable law and the [OpenAI terms](https://openai.com/policies/terms-of-use/).

## Supplied by the system

KUON loads fonts and application icons at runtime. The checkout contains no font binaries, icon packs, recordings or third-party executables. The Nimb test uses digital silence. The media shown in the screenshots is an actual silent file being played by mpv.

- Noto Sans and Noto Sans CJK use the [SIL Open Font License 1.1](https://openfontlicense.org/open-font-license-official-text/). Monospace text uses the system alias. JetBrains Mono is an optional OFL 1.1 choice.
- Application icons are resolved from the installed desktop entries and icon theme. Their individual upstream licenses apply.
- The tested Arch packages declare [Niri](https://github.com/niri-wm/niri) under GPL-3.0-or-later, [Quickshell](https://quickshell.org/) under LGPL-3.0-only, [Foot](https://codeberg.org/dnkl/foot) under MIT and [SDDM](https://github.com/sddm/sddm) under GPL-2.0-or-later.
- Qt 6 components are available under their [applicable Qt licenses](https://www.qt.io/licensing/), including LGPL-3.0 and GPL-3.0 options for the modules used here. See `pacman -Qi` and `/usr/share/licenses` for installed package details.
