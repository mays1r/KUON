import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../components"
import "../services"
import "../theme"

Row {
    id: status
    required property string outputName
    required property bool compact
    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
    spacing: compact ? 10 : 16

    SystemClock { id: clock; precision: SystemClock.Minutes }
    Item {
        width: volume.width + 26; height: 32
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: Media.muted || !Media.audio ? "mute" : "sound"
            ink: Media.audio ? Theme.text : Theme.muted
        }
        Meta {
            id: volume
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: !Media.audio ? "—" : Media.muted ? Prefs.tr("Выкл", "Off") : Media.volume + "%"
            color: Theme.text
        }
        MouseArea {
            anchors.fill: parent
            enabled: !!Media.audio
            cursorShape: Qt.PointingHandCursor
            onClicked: Media.mute()
            onWheel: event => Media.setVolume(Media.volume + (event.angleDelta.y > 0 ? 4 : -4))
        }
    }
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: !SystemInfo.network ? "offline" : SystemInfo.wifi ? "wifi" : "ethernet"
            ink: SystemInfo.network ? Theme.text : Theme.muted
        }
        Label {
            visible: !status.compact
            width: Math.min(130, implicitWidth)
            anchors.verticalCenter: parent.verticalCenter
            text: SystemInfo.connection
            font.pixelSize: 12; color: SystemInfo.network ? Theme.text : Theme.muted
        }
    }
    Row {
        visible: SystemInfo.hasBattery
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "battery"
            ink: SystemInfo.battery?.state === UPowerDeviceState.Charging ? Theme.rose : Theme.text
        }
        Meta {
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round((SystemInfo.battery?.percentage ?? 0) * 100) + "%"
            color: Theme.text
        }
    }
    Rectangle { width: 1; height: 18; color: Theme.line; anchors.verticalCenter: parent.verticalCenter }
    Meta {
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatDateTime(clock.date, "HH:mm")
        font.pixelSize: 14
        font.weight: Font.DemiBold
        color: Theme.ivory
    }
}
