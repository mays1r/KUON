pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    spacing: 10
    component Setting: Toggle {
        required property string option
        width: parent.width
        checked: Prefs.desktop[option]
        onClicked: Personal.request(option, !checked)
    }
    Heading { width: parent.width; text: Prefs.tr("Панель задач", "Taskbar"); hint: Theme.panelHeight + " px" }
    Setting { option: "compactPanel"; title: Prefs.tr("Компактная панель", "Compact taskbar") }
    Setting { option: "labels"; title: Prefs.tr("Подписи окон при наличии места", "Window titles when space permits") }
    Setting { option: "occupiedOnly"; title: Prefs.tr("Скрывать пустые рабочие столы", "Hide empty workspaces") }
    Setting { option: "panelAccent"; title: Prefs.tr("Акцентная линия сверху", "Accent line along the top") }
    Heading { width: parent.width; text: Prefs.tr("Часы", "Clock") }
    Setting { option: "showDate"; title: Prefs.tr("Дата рядом со временем", "Show date next to time") }
    Setting { option: "twelveHour"; title: Prefs.tr("12-часовой формат", "12-hour clock") }
}
