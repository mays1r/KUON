pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import "../components"
import "../services"
import "../theme"

Row {
    id: status
    required property string outputName
    required property bool compact
    anchors { right: parent.right; rightMargin: compact ? 7 : 12; verticalCenter: parent.verticalCenter }
    property Item mark: null
    spacing: compact ? 1 : 2
    SystemClock { id: clock; precision: SystemClock.Minutes }

    component Indicator: Hit {
        id: button
        required property string page
        property string glyph: ""
        property string title: ""
        property bool accent: false
        property bool online: true
        height: Theme.buttonHeight
        width: content.width + (status.compact ? 13 : 16)
        onHoveredChanged: {
            if (hovered) status.mark = button;
            else if (status.mark === button) status.mark = null;
        }
        selected: Ui.view === page && Ui.output === status.outputName
        onClicked: Ui.toggle(page, status.outputName)
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 6
            Icon {
                visible: !!button.glyph
                name: button.glyph; size: Theme.panelIcon
                anchors.verticalCenter: parent.verticalCenter
                ink: button.selected || button.accent ? Theme.rose : button.online ? Theme.ivory : Theme.muted
            }
            Label {
                visible: !!button.title
                anchors.verticalCenter: parent.verticalCenter
                width: button.page === "calendar" ? implicitWidth : Math.min(124, implicitWidth)
                text: button.title
                font.family: button.page === "network" ? Theme.sans : Theme.mono
                font.pixelSize: button.page === "calendar" ? Math.max(14, Theme.panelIcon - 3) : 12
                font.weight: button.page === "calendar" ? Font.DemiBold : Font.Normal
                color: button.selected ? Theme.rose : button.online ? Theme.ivory : Theme.muted
            }
        }
    }

    Indicator {
        page: "audio"
        description: Prefs.tr("Звук", "Sound") + (!online ? "" : Media.muted ? Prefs.tr(" · Выкл", " · Muted") : " · " + Media.volume + "%")
        glyph: Media.muted || !Media.audio ? "mute" : "sound"
        online: !!Media.audio
        WheelHandler {
            enabled: !!Media.audio
            onWheel: event => Media.setVolume(Media.volume + (event.angleDelta.y > 0 ? 4 : -4))
        }
    }
    Indicator {
        page: "network"
        description: SystemInfo.connection
        glyph: !SystemInfo.network ? "offline" : SystemInfo.wifi ? "wifi" : "ethernet"
        online: !!SystemInfo.network
    }
    Indicator {
        page: "bluetooth"; glyph: "bluetooth"; description: "Bluetooth"
        readonly property var adapters: Bluetooth.adapters
        readonly property var radio: adapters.values[0]
        online: radio?.enabled ?? false
        accent: online && radio.devices.values.some(d => d.connected)
    }
    Indicator {
        page: "power"
        glyph: SystemInfo.hasBattery ? "battery" : "power"
        description: Prefs.tr("Питание", "Power")
        accent: SystemInfo.battery?.state === UPowerDeviceState.Charging
        title: SystemInfo.hasBattery ? Math.round((SystemInfo.battery?.percentage ?? 0) * 100) + "%" : ""
    }
    Indicator {
        visible: SystemInfo.inbox
        page: "inbox"; glyph: "bell"
        description: Prefs.tr("Уведомления", "Notifications")
    }
    Rectangle { width: 1; height: 18; color: Theme.line; anchors.verticalCenter: parent.verticalCenter }
    Indicator {
        page: "calendar"
        idle: Theme.layer
        border.color: hovered || selected ? Theme.tint : Theme.edge
        title: Qt.formatDateTime(clock.date, (Prefs.desktop.showDate ? "dd.MM  " : "") + (Prefs.desktop.twelveHour ? "hh:mm AP" : "HH:mm"))
        description: Prefs.tr("Календарь", "Calendar")
    }
}
