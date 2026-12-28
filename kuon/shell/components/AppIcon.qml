import QtQuick
import Quickshell
import "../theme"

Item {
    id: badge
    property string icon: ""
    property int size: 24
    implicitWidth: size
    implicitHeight: size
    Image {
        id: image
        anchors.fill: parent
        sourceSize: Qt.size(badge.size, badge.size)
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        source: !badge.icon ? "" : badge.icon.startsWith("/") ? "file://" + badge.icon
                : Quickshell.iconPath(badge.icon, true)
    }
    Icon {
        anchors.centerIn: parent
        size: badge.size
        name: "window"
        ink: Theme.rose
        visible: image.status !== Image.Ready
    }
}
