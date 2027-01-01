pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../theme"
import "../services"

// Created only while viewing a photograph. The actual desktop is left intact.
PanelWindow { // qmllint disable uncreatable-type
    id: preview
    required property string screenName
    required property var item
    property string fit: item?.fit || "cover"
    property int shade: item?.dim || 0
    signal dismissed()
    signal chosen(string image, string fit, int dim)

    screen: Quickshell.screens.find(s => s.name === screenName) || Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kuon-wall-preview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: Theme.bg
    visible: !!item

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: preview.dismissed()
        Keys.onReturnPressed: if (accept.enabled) accept.clicked()
        Keys.onEnterPressed: if (accept.enabled) accept.clicked()
        Wallpaper {
            id: wall
            anchors.fill: parent
            choice: preview.item?.image || ""
            fit: preview.fit; dim: preview.shade
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: preview.dismissed()
        }
        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 22 }
            width: Math.min(678, parent.width - 24); height: controls.implicitHeight + 28
            color: Theme.fade(Theme.frame, .96)
            border.color: Theme.tint
            radius: Theme.corner(3)
            topRightRadius: Theme.corner(16)
            Column {
                id: controls
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: 11
                Heading {
                    width: parent.width
                    text: preview.item?.title || ""
                    hint: preview.screenName
                }
                Row {
                    width: parent.width
                    visible: !wall.classic
                    spacing: 12
                    Choice {
                        width: Math.round(parent.width * .59)
                        dense: true
                        values: ["cover", "contain", "stretch"]
                        labels: Prefs.ru ? ["Заполнить", "Вместить", "Растянуть"] : ["Fill", "Fit", "Stretch"]
                        current: preview.fit
                        onPicked: mode => preview.fit = mode
                    }
                    RangeBar {
                        width: parent.width - Math.round(parent.width * .59) - parent.spacing; height: 48
                        from: 0; to: 65; step: 5; value: preview.shade
                        displayValue: value + "%"
                        label: Prefs.tr("Затемнение", "Dimming")
                        onMoved: n => preview.shade = n
                    }
                }
                Row {
                    width: parent.width; spacing: 8
                    Action {
                        id: closeButton
                        height: 36; label: Prefs.tr("Отмена", "Cancel"); hint: "Esc"
                        onClicked: preview.dismissed()
                    }
                    Label {
                        width: Math.max(0, parent.width - closeButton.width - accept.width - 16)
                        height: 36; color: Theme.muted; font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                        text: wall.error ? Prefs.tr("Не удалось открыть", "Could not load")
                            : Personal.failed && Personal.action === "wall" ? Personal.message
                            : Prefs.tr("Предпросмотр", "Preview")
                    }
                    Action {
                        id: accept
                        icon: "check"; height: 36; idle: Theme.shadow; ink: Theme.ivory
                        label: Prefs.tr("Применить", "Apply")
                        enabled: wall.ready && !Personal.busy
                        onClicked: preview.chosen(wall.choice, preview.fit, preview.shade)
                    }
                }
            }
        }
    }
}
