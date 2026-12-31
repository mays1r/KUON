pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

// Two values fit inside half of the island even on fractional outputs.
Item {
    id: tile
    required property string first
    required property string second
    required property string primary
    required property string secondary
    property int firstFill: -1
    property int secondFill: -1

    component Value: Column {
        id: cell
        required property string title
        required property string amount
        required property int fill
        anchors.verticalCenter: parent.verticalCenter
        width: Math.floor(tile.width / 2) - 22
        spacing: 5
        Label {
            width: parent.width
            text: cell.title; color: Theme.rose
            font.pixelSize: 11; font.weight: Font.DemiBold
            font.letterSpacing: 0.6
        }
        Meta {
            width: parent.width
            text: cell.amount; color: Theme.ivory
            font.pixelSize: text.length >= 8 ? 13 : 15
            font.weight: Font.DemiBold
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
        }
        Rectangle {
            visible: cell.fill >= 0; height: 2; width: parent.width
            color: Theme.edge
            Rectangle {
                width: cell.fill * parent.width / 100; height: 2
                color: Theme.rose
                Behavior on width { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
            }
        }
    }

    Value { x: 12; title: tile.first; amount: tile.primary; fill: tile.firstFill }
    Rectangle { width: 1; height: 28; anchors.centerIn: parent; color: Theme.line }
    Value { x: Math.floor(width + 32); title: tile.second; amount: tile.secondary; fill: tile.secondFill }
}
