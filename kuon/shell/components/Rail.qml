import QtQuick
import "../theme"

Rectangle {
    id: rail
    required property real fraction
    implicitHeight: 6
    radius: 2
    color: Theme.classic ? "#443846" : Theme.edge
    Rectangle {
        width: Math.max(0, Math.min(1, rail.fraction)) * parent.width
        height: parent.height
        radius: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.classic ? "#94405f" : Theme.crimson }
            GradientStop { position: 1; color: Theme.classic ? "#cd7794" : Theme.tint }
        }
    }
}
