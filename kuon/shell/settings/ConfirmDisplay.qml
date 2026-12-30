pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: modal
    visible: Displays.pending
    color: "#d10b0a0c"
    onVisibleChanged: if (visible) undo.forceActiveFocus()
    Keys.onEscapePressed: Displays.respond(false)
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    Card {
        width: Math.min(450, parent.width - 28); height: body.height + 44
        anchors.centerIn: parent; accent: Theme.tint
        Column {
            id: body
            x: 22; y: 22; width: parent.width - 44; spacing: 18
            Heading {
                width: parent.width; text: Displays.target
                hint: Displays.confirming ? Displays.seconds + " s" : "…"
            }
            Note {
                color: Theme.ivory; font.pixelSize: 16
                text: Displays.confirming
                    ? Prefs.tr("Сохранить новый режим? Без подтверждения вернётся прежний.", "Keep the new mode? It will revert unless you confirm.")
                    : Prefs.tr("Проверка режима…", "Checking mode…")
            }
            Row {
                spacing: 10
                Action {
                    id: undo
                    label: Prefs.tr("Вернуть", "Revert")
                    icon: "reboot"; idle: Theme.raised
                    KeyNavigation.tab: keep; KeyNavigation.backtab: keep
                    onClicked: Displays.respond(false)
                }
                Action {
                    id: keep
                    label: Prefs.tr("Сохранить", "Keep")
                    enabled: Displays.confirming && Displays.seconds > 0
                    icon: "check"; idle: Theme.shadow
                    KeyNavigation.tab: undo; KeyNavigation.backtab: undo
                    onClicked: Displays.respond(true)
                }
            }
        }
    }
}
