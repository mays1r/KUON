import QtQuick
import "../components"
import "../theme"
import "../services"

Card {
    id: root
    readonly property var info: SystemInfo.machine
    readonly property bool compact: height < 136
    accent: Theme.classic ? "#a95576" : Theme.tint
    topAccent: true

    Label {
        id: distro
        x: 12; y: root.compact ? 10 : 14
        width: parent.width - 24
        text: root.info.distro || "Linux"
        color: Theme.ivory; font.pixelSize: 13; font.weight: Font.DemiBold
    }
    Meta {
        anchors { top: distro.bottom; topMargin: 5; left: distro.left }
        visible: root.height >= 150
        width: distro.width
        text: "Niri " + (Prefs.versions.NIRI || "") + "  /  Wayland"
        font.pixelSize: 11
    }

    component Gauge: Item {
        required property string caption
        required property string reading
        required property real fraction
        height: 30
        Label {
            text: parent.caption
            color: Theme.muted; font.pixelSize: 12
        }
        Meta {
            text: parent.reading
            color: Theme.text; font.pixelSize: 11
            anchors.right: parent.right
        }
        Rail {
            width: parent.width
            anchors.bottom: parent.bottom
            fraction: parent.fraction
        }
    }
    Column {
        anchors { left: distro.left; bottom: parent.bottom; bottomMargin: root.compact ? 12 : 16 }
        width: distro.width
        spacing: root.compact ? 10 : 14
        Gauge {
            width: parent.width
            visible: SystemInfo.memoryLoad >= 0 && root.height > 82
            caption: Prefs.tr("Память", "Memory")
            reading: Math.round(SystemInfo.memoryLoad * 100) + "%"
            fraction: SystemInfo.memoryLoad
        }
        Gauge {
            visible: root.height >= 116 && !!root.info.home
            width: parent.width
            caption: Prefs.tr("Диск", "Disk")
            fraction: root.info.home ? 1 - root.info.homeFree / root.info.home : 0
            reading: Math.round(fraction * 100) + "%"
        }
    }
}
