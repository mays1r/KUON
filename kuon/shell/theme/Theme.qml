pragma Singleton

import QtQuick

QtObject {
    id: theme
    property var design: ({})
    property int panelHeight: 44
    readonly property string palette: design.palette || "archive"
    readonly property string paletteName: paletteTitle(palette)
    function paletteTitle(name: string): string {
        return name === "silver" ? "SILVER TYPE" : name === "polar" ? "POLAR GRAPHITE"
            : name === "claret" ? "DARK CLARET" : "BLACK ARCHIVE";
    }
    readonly property color layer: design.canvas || "#111013"
    readonly property color text: design.ink || "#e9e3e1"
    readonly property color rose: design.accent || "#e89ab1"
    readonly property string accent: rose.toString() === "#d7b3ea" ? "iris" : rose.toString() === "#efa0a8" ? "wine"
        : rose.toString() === "#e89ab1" ? "rose" : "custom"
    readonly property bool iris: accent === "iris"
    readonly property bool wine: accent === "wine"
    readonly property bool classic: palette === "archive" && layer.toString() === "#111013" && text.toString() === "#e9e3e1" && accent !== "custom"
    readonly property bool monoTone: palette === "silver"
    readonly property bool cold: palette === "polar"
    readonly property int stroke: design.stroke ?? 1
    readonly property int rounding: design.rounding ?? 12
    readonly property real sheetAlpha: (design.opacity ?? 100) / 100
    readonly property real barAlpha: (design.barOpacity ?? 100) / 100
    readonly property real nimbAlpha: (design.nimbOpacity ?? 100) / 100

    function fade(c: color, alpha: real): color {
        return Qt.rgba(c.r, c.g, c.b, alpha);
    }
    function blend(a: color, b: color, weight: real): color {
        return Qt.tint(a, fade(b, weight));
    }
    function corner(px: real): real {
        return Math.round(px * rounding / 12);
    }

    // Keep the original archive and its two legacy accents pixel-for-pixel.
    readonly property color bg: classic ? "#0b0a0c" : blend(layer, "#000000", cold ? .30 : .36)
    readonly property color card: classic ? "#171419" : blend(layer, text, monoTone ? .053 : .035)
    readonly property color raised: classic ? "#201b21" : blend(layer, text, .077)
    readonly property color edge: classic ? "#322a32" : blend(layer, rose, monoTone ? .18 : .14)
    readonly property color ivory: classic ? "#e9dfd6" : blend(text, rose, .07)
    readonly property color muted: classic ? "#b2a3ad" : blend(layer, text, .69)
    readonly property color crimson: !classic ? blend(layer, rose, .58) : iris ? "#875d9b" : wine ? "#b63752" : "#ab4866"
    readonly property color dim: classic ? "#81596c" : blend(layer, rose, .48)
    readonly property color line: classic ? "#493240" : blend(layer, rose, .26)
    readonly property color hover: classic ? "#302530" : blend(layer, rose, .125)
    readonly property color selected: !classic ? blend(layer, rose, monoTone ? .16 : .20)
        : iris ? "#322739" : wine ? "#3c2029" : "#372330"
    readonly property color tint: !classic ? blend(layer, rose, .73) : iris ? "#a982b8" : wine ? "#c35268" : "#b55b79"
    readonly property color glow: classic ? "#f9d5df" : blend(text, "#ffffff", .6)
    readonly property color shadow: !classic ? blend(layer, rose, .32) : iris ? "#543761" : wine ? "#682b3b" : "#632f49"
    readonly property color grid: classic ? Qt.rgba(229/255, 207/255, 221/255, .027) : fade(text, .035)
    readonly property color frame: classic ? "#100f12" : blend(layer, bg, .22)
    readonly property color rim: classic && accent === "rose" ? "#a85571" : tint
    readonly property string sans: "Noto Sans"
    readonly property string mono: "monospace"
    readonly property string jp: "Noto Sans CJK JP"
    readonly property bool hasKanji: Qt.fontFamilies().some(s => /CJK|Source Han|IPAGothic|Meiryo|WenQuanYi/.test(s))

    readonly property int panelIcon: Math.round(18 + (panelHeight - 44) * 0.35)
    readonly property int buttonHeight: panelHeight - 8
    readonly property int nimbHeight: design.nimbHeight || 34
    readonly property int nimbWidth: design.nimbWidth || 254
    readonly property int reaction: 152
    readonly property int transition: 260
    readonly property int islandMotion: design.nimbTime || 308
    readonly property int closeDelay: 190
}
