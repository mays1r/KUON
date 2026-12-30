pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    spacing: 15
    Heading { width: parent.width; text: Prefs.tr("Акцент", "Accent"); hint: "BLACK ARCHIVE" }
    Accents {}
    AccessibleSize {}
    Heading { width: parent.width; text: Prefs.tr("Другие параметры", "Related settings") }
    Action {
        width: parent.width; idle: Theme.layer
        label: Prefs.tr("Панель задач и часы", "Taskbar and clock")
        icon: "panel"; hint: "→"
        onClicked: Ui.settings("panel")
    }
    Action {
        width: parent.width; idle: Theme.layer
        label: Prefs.tr("Рамки и отступы окон", "Window borders and gaps")
        icon: "window"; hint: "→"
        onClicked: Ui.settings("layout")
    }
}
