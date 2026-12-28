import QtQuick
import "../theme"

Rectangle {
    id: card
    property color accent: "transparent"
    property bool topAccent: false
    radius: 3
    topRightRadius: 12
    color: Theme.card
    border.color: Theme.edge
    border.width: 1

    Rectangle {
        x: 0
        y: 1
        width: card.topAccent ? parent.width - card.topRightRadius : 3
        height: card.topAccent ? 2 : parent.height - 2
        radius: 1
        color: card.accent
        visible: color.a > 0
    }
}
