import QtQuick
import "../theme"

Rectangle {
    color: Theme.fade(Theme.frame, Theme.sheetAlpha)
    border.width: Theme.stroke
    border.color: Theme.edge
    radius: Theme.corner(3)
    bottomRightRadius: Theme.corner(12)
    Rectangle { x: 1; height: 2; width: parent.width - 2; color: Theme.rim; radius: 1 }
    // Keep background clicks inside the frame from reaching the dismiss surface.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
}
