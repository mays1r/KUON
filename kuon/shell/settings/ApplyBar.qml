import QtQuick
import "../theme"
import "../components"
import "../services"

Item {
    id: bar
    property bool changed: false
    property bool canReset: false
    signal apply()
    signal reset()
    height: 38
    Action {
        label: Prefs.tr("Восстановить", "Restore defaults")
        icon: "reboot"; height: parent.height
        enabled: bar.canReset && !Personal.busy
        onClicked: bar.reset()
    }
    Action {
        anchors.right: parent.right
        enabled: bar.changed && !Personal.busy
        label: Prefs.tr("Применить", "Apply")
        width: 142; height: parent.height
        icon: "check"; idle: Theme.shadow; ink: Theme.ivory
        border.color: Theme.tint
        onClicked: bar.apply()
    }
}
