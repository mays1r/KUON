pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 14
    property string action: "terminalKey"
    readonly property var keys: SystemInfo.keys.reduce((set, g) => set.concat(g.combos), [])
    Heading { width: parent.width; text: Prefs.tr("Быстрый запуск", "Quick launch"); hint: Prefs.mod + " + …" }
    Choice {
        current: page.action
        values: ["terminalKey", "browserKey", "nimbKey"]
        labels: Prefs.ru ? ["Терминал", "Браузер", "Нимб"] : ["Terminal", "Browser", "Nimb"]
        onPicked: v => page.action = v
    }
    Flow {
        width: parent.width
        spacing: 5
        Repeater {
            model: 26
            Action {
                required property int index
                label: String.fromCharCode(65 + index)
                width: 44; height: 38
                selected: Prefs.desktop[page.action] === label
                idle: Theme.raised
                enabled: selected || !page.keys.includes("Mod+" + label)
                border.color: activeFocus ? Theme.rose : selected ? Theme.tint : Theme.edge
                onClicked: if (!selected) Personal.request(page.action, label)
            }
        }
    }
    Note {
        visible: Prefs.remappedS
        text: Prefs.tr("Сохранено ваше действие для ", "Your custom action takes priority on ")
            + Prefs.mod + "+S. " + Prefs.tr("Настройки открывает ", "Open Settings with ") + Prefs.settingsShortcut + "."
        color: Theme.rose
    }
    Note {
        text: Prefs.tr("Занятые буквы затемнены. Второе сочетание для терминала сохраняется — ", "Dimmed letters are reserved. The terminal also keeps ") + Prefs.mod + "+Enter."
    }
    Action {
        width: parent.width; height: 44; idle: Theme.layer
        icon: "keyboard"; label: Prefs.tr("Все сочетания клавиш", "All keyboard shortcuts")
        hint: Prefs.mod + "+F1"
        onClicked: Ui.toggle("keys", Ui.output)
    }
}
