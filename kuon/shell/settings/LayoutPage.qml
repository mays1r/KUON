pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    spacing: 14
    Heading { width: parent.width; text: Prefs.tr("Окна", "Windows"); hint: "NIRI" }
    OptionRange { option: "gaps"; label: Prefs.tr("Отступы", "Gaps"); from: 0; to: 40; suffix: " px" }
    OptionRange { option: "ring"; label: Prefs.tr("Рамка фокуса", "Focus ring"); from: 0; to: 6; suffix: " px" }
    OptionRange { option: "radius"; label: Prefs.tr("Скругление углов", "Corner radius"); from: 0; to: 20; suffix: " px" }
    Choice {
        title: Prefs.tr("Ширина новых колонок", "New column width")
        option: "width"; values: [33, 50, 67, 75, 100]
        labels: ["⅓", "50 / 50", "⅔", "75%", "100%"]
    }
    Action {
        width: parent.width; icon: "window"; idle: Theme.raised
        label: Prefs.tr("Активная колонка на пол-экрана", "Half width for the active column")
        hint: Prefs.mod + "+\\"
        enabled: Niri.windows.some(w => w.is_focused && !w.is_floating)
        onClicked: Niri.action("SetColumnWidth", {change:{SetProportion:50}})
    }
    Choice {
        title: Prefs.tr("Центрирование активной колонки", "Center focused column")
        option: "center"; values: ["never", "on-overflow", "always"]
        labels: Prefs.ru ? ["Нет", "При нехватке места", "Всегда"] : ["Never", "On overflow", "Always"]
    }
    Toggle {
        width: parent.width
        title: Prefs.tr("Повторное нажатие возвращает на предыдущий стол", "Press the active workspace shortcut again to go back")
        checked: Prefs.desktop.workspaceBack
        onClicked: Personal.request("workspaceBack", !checked)
    }
    Action {
        width: parent.width; label: Prefs.tr("Акцент рамки и интерфейса", "Frame and interface accent")
        icon: "settings"; hint: "→"
        onClicked: Ui.settings("style")
    }
}
