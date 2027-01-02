pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../services"
import "../components"

Card {
    id: banner
    readonly property bool shortRow: height < 155
    readonly property bool tiny: height < 128
    readonly property bool tight: height < 94
    readonly property int padding: shortRow ? 14 : 20
    readonly property var system: visible ? Extensions.samples?.system : undefined
    readonly property var cpu: system?.cpu?.percent
    readonly property var memory: system?.memory
    readonly property int portrait: Math.round(Math.min(width * .23, height - (shortRow ? 35 : 45)))
    readonly property int span: Math.max(0, album.x - padding - 26)
    property real progress

    accent: Theme.tint
    border.color: Theme.line; topRightRadius: 22
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Theme.selected }
        GradientStop { position: 0.54; color: Theme.card }
        GradientStop { position: 1; color: Theme.layer }
    }
    GridLines { anchors.fill: parent; pitch: 29; ink: Qt.rgba(.91, .83, .86, .044) }
    NumberAnimation on progress {
        running: banner.visible
        from: 0; to: 1; duration: Math.round(Prefs.duration * 1.6)
        easing.type: Easing.OutCubic
    }

    Meta {
        id: code
        x: banner.padding; y: banner.tight ? 5 : banner.shortRow ? 10 : 14
        width: banner.span
        color: Theme.rose; font.pixelSize: 10
        font.letterSpacing: banner.width < 600 ? 1.5 : 2.5
        text: Theme.paletteName + "   /   IDENTITY"
    }
    Label {
        id: title
        x: banner.padding - 2 + (banner.progress - 1) * 8
        y: code.y + code.height - (banner.shortRow ? 4 : 5)
        text: "KUON"
        style: Text.Raised; styleColor: Theme.shadow
        font.pixelSize: banner.tight ? 24 : banner.tiny ? 29 : banner.shortRow ? 34 : 48; font.weight: Font.ExtraBold
        font.letterSpacing: 1.2; color: Theme.ivory
    }
    Hit {
        id: version
        anchors { left: title.right; leftMargin: 10; verticalCenter: title.verticalCenter; verticalCenterOffset: 3 }
        description: Prefs.tr("О системе", "About")
        width: link.implicitWidth + 35; height: 29
        onClicked: Ui.settings("about")
        Meta {
            id: link
            x: 7; anchors.verticalCenter: parent.verticalCenter
            text: "v" + Prefs.version
            color: version.hovered ? Theme.glow : Theme.rose
        }
        Icon {
            name: "arrow"; size: 14; rotation: -45; ink: Theme.rose
            anchors { left: link.right; leftMargin: 5; verticalCenter: parent.verticalCenter }
        }
    }
    Rectangle {
        visible: !banner.shortRow
        x: banner.padding; y: title.y + title.height + 3
        width: banner.span; height: 1; color: Theme.line
    }
    Grid {
        id: meters
        columns: banner.tiny ? 2 : 1
        visible: !!banner.system
        anchors { left: parent.left; leftMargin: banner.padding; bottom: parent.bottom; bottomMargin: banner.tight ? 6 : banner.shortRow ? 10 : 16 }
        width: banner.span
        spacing: banner.tiny ? 16 : banner.shortRow ? 5 : 9

        component Meter: Column {
            id: meter
            required property string label
            required property string caption
            required property var value
            required property color ink
            width: banner.tiny ? Math.floor((meters.width - meters.spacing) / 2) : meters.width; spacing: 3
            Item {
                width: parent.width; height: banner.shortRow ? 15 : 17
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: meter.label; color: Theme.text
                    font.pixelSize: 12; font.weight: Font.DemiBold
                }
                Meta {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: meter.caption
                    color: Theme.ivory; font.pixelSize: 12
                }
            }
            Rectangle {
                width: parent.width; height: banner.shortRow ? 5 : 7
                radius: 1; color: Theme.classic ? "#463b48" : Theme.edge
                Rectangle {
                    height: parent.height; radius: 1
                    property real fraction: (meter.value || 0) / 100
                    width: parent.width * fraction * banner.progress
                    color: meter.ink
                    Behavior on fraction { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                }
            }
        }
        Meter {
            label: Prefs.tr("Процессор", "Processor"); ink: Theme.tint
            value: banner.cpu ?? null
            caption: value == null ? "—" : value + "%"
        }
        Meter {
            label: Prefs.tr("Память", "Memory"); ink: Theme.rose
            value: banner.memory?.percent ?? null
            caption: !banner.memory ? "—" : banner.tiny ? value + "%"
                : (banner.memory.used / 1048576).toFixed(1) + " / " + (banner.memory.total / 1048576).toFixed(1)
                  + Prefs.tr(" ГиБ", " GiB") + "  ·  " + value + "%"
        }
    }
    Action {
        visible: !meters.visible
        height: banner.tight ? 26 : 34
        anchors { left: parent.left; leftMargin: banner.padding - 8; bottom: parent.bottom; bottomMargin: banner.tiny ? 3 : 16 }
        icon: "plugins"; label: Prefs.tr("Настроить плагины", "Manage plugins")
        onClicked: Ui.settings("plugins")
    }
    Hit {
        id: album
        width: banner.portrait + 12; height: parent.height - 12
        anchors { right: parent.right; rightMargin: banner.padding; verticalCenter: parent.verticalCenter }
        description: Prefs.tr("Открыть плагины", "Open plugins")
        onClicked: Ui.settings("plugins")
        hoverColor: "transparent"
        Rectangle {
            x: 11; y: banner.shortRow ? 11 : 16
            width: banner.portrait; height: width
            color: Theme.bg; border.color: Theme.dim
            rotation: 3
        }
        Rectangle {
            x: 4; y: (banner.shortRow ? 5 : 10) + (1 - banner.progress) * 8
            width: banner.portrait; height: width
            property real tilt: album.hovered || album.activeFocus ? -3 : 2
            Behavior on tilt { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
            rotation: tilt + (1 - banner.progress) * 9
            scale: album.hovered || album.activeFocus ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
            color: Theme.ivory; radius: 2; border.color: Theme.rose
            Image {
                anchors.fill: parent; anchors.margins: 4
                source: "../assets/kitten.jpg"
                asynchronous: true; sourceSize: Qt.size(336, 336)
                fillMode: Image.PreserveAspectCrop
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: 4
                border.color: "#60493240"; color: "transparent"
            }
        }
        Meta {
            anchors { bottom: parent.bottom; bottomMargin: banner.shortRow ? 0 : 2; horizontalCenter: parent.horizontalCenter }
            text: Prefs.tr("котик.exe", "kitty.exe") + " ↗"
            color: album.hovered ? Theme.glow : Theme.rose
            font.pixelSize: 11
        }
    }
}
