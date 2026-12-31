import QtQuick
import "../theme"

Rectangle {
    id: root
    property alias text: label.text
    property alias hint: suffix.text
    implicitHeight: 32
    radius: 2
    topRightRadius: 9
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Theme.selected }
        GradientStop { position: 0.8; color: Theme.card }
    }
    Rectangle { width: 3; height: parent.height; color: Theme.tint; radius: 1 }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
    Label {
        id: label
        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
        width: parent.width - suffix.width - 28
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.8
        font.pixelSize: 13
        font.weight: Font.Bold
        color: Theme.ivory
    }
    Meta {
        id: suffix
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        color: Theme.rose
    }
}
