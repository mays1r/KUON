pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"

Column {
    spacing: 16
    Heading { width: parent.width; text: Prefs.tr("Интерфейс KUON", "KUON interface") }
    Toggle {
        width: parent.width
        title: Prefs.tr("Анимация интерфейса", "Interface motion")
        checked: Prefs.motion
        onClicked: Personal.request("animations", !checked)
    }
    Choice {
        enabled: Prefs.motion; opacity: enabled ? 1 : .5
        title: Prefs.tr("Скорость меню и панелей", "Menu and panel speed")
        option: "uiSpeed"; values: [75, 100, 125, 150]; labels: values.map(v => v + "%")
    }
    Note {
        text: Prefs.tr("Нимб сохраняет свою длительность. Отключение анимации действует и на него.",
                       "Nimb keeps its own timing. Disabling interface motion also stops its animation.")
    }
    Heading { width: parent.width; text: Prefs.tr("Окна и рабочие столы", "Windows & workspaces"); hint: "NIRI" }
    Toggle {
        width: parent.width
        title: Prefs.tr("Анимация окон", "Window motion")
        checked: Prefs.desktop.windowMotion
        onClicked: Personal.request("windowMotion", !checked)
    }
    Choice {
        enabled: Prefs.desktop.windowMotion; opacity: enabled ? 1 : .5
        title: Prefs.tr("Скорость переходов Niri", "Niri transition speed")
        option: "windowSpeed"; values: [75, 100, 125, 150]; labels: values.map(v => v + "%")
    }
}
