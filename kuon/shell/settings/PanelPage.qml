pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    spacing: 8
    component Setting: Toggle {
        required property string option
        width: parent.width
        checked: Prefs.desktop[option]
        onClicked: Personal.request(option, !checked)
    }
    Heading { width: parent.width; text: Prefs.tr("Панель задач", "Taskbar"); hint: Theme.panelHeight + " px" }
    Setting { option: "compactPanel"; title: Prefs.tr("Компактная панель", "Compact taskbar") }
    Setting { option: "labels"; title: Prefs.tr("Подписи окон при наличии места", "Window titles when space permits") }
    Setting { option: "panelAccent"; title: Prefs.tr("Акцентная линия сверху", "Accent line along the top") }
    Heading { width: parent.width; text: Prefs.tr("Рабочие столы", "Workspaces"); hint: Prefs.mod + "+1…9" }
    Flow {
        id: spaces
        width: parent.width; spacing: 8
        readonly property bool inlineControls: width >= 400
        Choice {
            width: spaces.inlineControls ? 162 : spaces.width
            topPadding: spaces.inlineControls ? 7 : 0
            option: "workspaceStyle"
            values: ["icons", "numbers"]
            labels: Prefs.ru ? ["Значки", "Числа"] : ["Icons", "Numbers"]
        }
        Toggle {
            width: spaces.width - (spaces.inlineControls ? 170 : 0)
            title: Prefs.tr("Все столы", "Show all")
            checked: !Prefs.desktop.occupiedOnly
            onClicked: Personal.request("occupiedOnly", checked)
        }
    }
    Heading { width: parent.width; text: Prefs.tr("Часы", "Clock") }
    Setting { option: "showDate"; title: Prefs.tr("Дата рядом со временем", "Show date next to time") }
    Setting { option: "twelveHour"; title: Prefs.tr("12-часовой формат", "12-hour clock") }
}
