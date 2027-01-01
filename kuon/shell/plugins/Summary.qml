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

    readonly property bool stack: width < 189
    component Value: Column {
        id: cell
        required property string title
        required property string amount
        required property int fill
        visible: !tile.stack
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

    Loader {
        anchors.fill: parent
        active: tile.stack
        sourceComponent: Column {
            topPadding: 7
            spacing: 3
            Repeater {
                model: 2
                Row {
                    required property int index
                    x: 9; height: 25; spacing: 4
                    Meta {
                        width: 28; height: 25; color: Theme.rose; font.pixelSize: 11
                        text: (parent.index === 0 ? tile.first : tile.second).split(" ")[0]
                    }
                    Meta {
                        width: Math.max(0, tile.width - 50); height: 25; color: Theme.ivory
                        text: parent.index === 0 ? tile.primary : tile.secondary
                        font.pixelSize: 13; minimumPixelSize: 9; fontSizeMode: Text.HorizontalFit
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }
    }
    Value { x: 12; title: tile.first; amount: tile.primary; fill: tile.firstFill }
    Rectangle { visible: !tile.stack; width: 1; height: 28; anchors.centerIn: parent; color: Theme.line }
    Value { x: Math.floor(width + 32); title: tile.second; amount: tile.secondary; fill: tile.secondFill }
}
