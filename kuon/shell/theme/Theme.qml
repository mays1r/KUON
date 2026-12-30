pragma Singleton

import QtQuick

QtObject {
    readonly property color bg: "#0b0a0c"
    readonly property color layer: "#111013"
    readonly property color card: "#171419"
    readonly property color raised: "#201b21"
    readonly property color edge: "#322a32"
    readonly property color text: "#e9e3e1"
    readonly property color ivory: "#e9dfd6"
    readonly property color muted: "#b2a3ad"
    readonly property color rose: "#e89ab1"
    readonly property color crimson: "#ab4866"
    readonly property color dim: "#81596c"

    readonly property color line: "#493240"
    readonly property color hover: "#302530"
    readonly property color selected: "#372330"
    readonly property color tint: "#b55b79"
    readonly property color glow: "#f9d5df"
    readonly property color shadow: "#632f49"
    readonly property color grid: Qt.rgba(229/255, 207/255, 221/255, .027)
    readonly property string sans: "Noto Sans"
    readonly property string mono: "monospace"
    readonly property string jp: "Noto Sans CJK JP"
    readonly property bool hasKanji: Qt.fontFamilies().some(s => /CJK|Source Han|IPAGothic|Meiryo|WenQuanYi/.test(s))

    readonly property int panelHeight: 42
    readonly property int nimbHeight: 26
    readonly property int reaction: 120
    readonly property int transition: 212
    readonly property int islandMotion: 264
    readonly property int closeDelay: 190
}
