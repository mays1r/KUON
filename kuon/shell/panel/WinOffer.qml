import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../theme"
import "../services"

// This small surface never claims a keyboard grab or reserves desktop space.
PanelWindow { // qmllint disable uncreatable-type
    visible: WinKey.allowed && !Ui.view
    anchors { left: true; bottom: true }
    margins.left: 10 // qmllint disable missing-property
    margins.bottom: Theme.panelHeight + 9 // qmllint disable missing-property
    implicitWidth: 394
    implicitHeight: content.height + 36
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "kuon-win-offer"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    color: "transparent"

    Frame {
        anchors.fill: parent
        Keys.onEscapePressed: if (!Personal.busy) Personal.request("winMode", "off")
        Column {
            id: content
            x: 18; y: 18; width: parent.width - 36; spacing: 12
            Heading { width: parent.width; text: Prefs.tr("Клавиша Win", "Win key"); hint: "KUON" }
            Note {
                color: Theme.ivory
                text: Prefs.tr("Открывать Пуск одиночным Win и показывать сочетания при удержании?",
                               "Tap Win to open Start and hold it to see shortcuts?")
            }
            Note {
                text: Prefs.tr("Для этих жестов KUON нужен доступ на чтение клавиатуры через evdev. Нажатия не сохраняются и не передаются. Права устройств не изменятся.",
                               "These gestures need read access to the keyboard via evdev. KUON never saves or sends keystrokes or changes device permissions.")
            }
            Row {
                width: parent.width; spacing: 8
                Action {
                    width: (parent.width - 8) / 2; height: 39
                    label: Prefs.tr("Оставить Win+A", "Keep Win+A")
                    idle: Theme.raised; enabled: !Personal.busy
                    onClicked: Personal.request("winMode", "off")
                }
                Action {
                    width: (parent.width - 8) / 2; height: 39
                    label: Prefs.tr("Включить", "Enable")
                    idle: Theme.shadow; ink: Theme.ivory; enabled: !Personal.busy
                    onClicked: {
                        Personal.request("winMode", "gestures");
                        Ui.settings("bindings", Ui.currentScreen);
                    }
                }
            }
        }
    }
}
