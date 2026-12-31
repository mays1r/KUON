pragma Singleton

import QtQuick

QtObject {
    property string accent: "rose"
    property int panelHeight: 44
    readonly property bool iris: accent === "iris"
    readonly property bool wine: accent === "wine"
    readonly property color bg: "#0b0a0c"
    readonly property color layer: "#111013"
    readonly property color card: "#171419"
    readonly property color raised: "#201b21"
    readonly property color edge: "#322a32"
    readonly property color text: "#e9e3e1"
    readonly property color ivory: "#e9dfd6"
    readonly property color muted: "#b2a3ad"
    readonly property color rose: iris ? "#d7b3ea" : wine ? "#efa0a8" : "#e89ab1"
    readonly property color crimson: iris ? "#875d9b" : wine ? "#b63752" : "#ab4866"
    readonly property color dim: "#81596c"

    readonly property color line: "#493240"
    readonly property color hover: "#302530"
    readonly property color selected: iris ? "#322739" : wine ? "#3c2029" : "#372330"
    readonly property color tint: iris ? "#a982b8" : wine ? "#c35268" : "#b55b79"
    readonly property color glow: "#f9d5df"
    readonly property color shadow: iris ? "#543761" : wine ? "#682b3b" : "#632f49"
    readonly property color grid: Qt.rgba(229/255, 207/255, 221/255, .027)
    readonly property string sans: "Noto Sans"
    readonly property string mono: "monospace"
    readonly property string jp: "Noto Sans CJK JP"
    readonly property bool hasKanji: Qt.fontFamilies().some(s => /CJK|Source Han|IPAGothic|Meiryo|WenQuanYi/.test(s))

    readonly property int panelIcon: Math.round(18 + (panelHeight - 44) * 0.35)
    readonly property int buttonHeight: panelHeight - 8
    readonly property int nimbHeight: 34
    readonly property int reaction: 152
    readonly property int transition: 260
    readonly property int islandMotion: 308
    readonly property int closeDelay: 190
}
