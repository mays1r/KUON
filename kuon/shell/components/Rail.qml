import QtQuick
import "../theme"

Rectangle {
    id: rail
    required property real fraction
    implicitHeight: 6
    radius: 2
    color: "#443846"
    Rectangle {
        width: Math.max(0, Math.min(1, rail.fraction)) * parent.width
        height: parent.height
        radius: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#94405f" }
            GradientStop { position: 1; color: "#cd7794" }
        }
    }
}
