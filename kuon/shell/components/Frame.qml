import QtQuick
import "../theme"

Rectangle {
    color: "#100f12"
    border.width: 1
    border.color: Theme.edge
    radius: 3
    bottomRightRadius: 12
    Rectangle { x: 1; height: 2; width: parent.width - 2; color: Theme.accent === "rose" ? "#a85571" : Theme.tint; radius: 1 }
    // Keep background clicks inside the frame from reaching the dismiss surface.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
}
