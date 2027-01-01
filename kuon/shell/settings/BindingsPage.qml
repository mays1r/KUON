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
    readonly property bool nativeTap: Prefs.controls === "release"
    readonly property bool gestures: Prefs.desktop.winMode === "gestures"
    Heading { width: parent.width; text: Prefs.tr("Клавиша Win", "Win key"); hint: Prefs.mod + "+A" }
    Toggle {
        visible: page.nativeTap
        width: parent.width
        title: Prefs.tr("Одиночный Win открывает Пуск", "Tap Win to toggle Start")
        checked: Prefs.nativeWin
        enabled: !Personal.busy
        onClicked: Personal.request("winMode", checked ? "off" : "native")
    }
    Toggle {
        width: parent.width
        title: page.nativeTap ? Prefs.tr("Удерживать Win для подсказки", "Hold Win for shortcuts")
                           : Prefs.tr("Win для Пуска и подсказки", "Tap Win for Start, hold for shortcuts")
        checked: page.gestures
        enabled: !Prefs.preview && !Personal.busy && (!page.nativeTap || Prefs.nativeWin)
        onClicked: Personal.request("winMode", checked ? (page.nativeTap ? "native" : "off") : "gestures")
    }
    Note {
        text: Prefs.preview ? Prefs.tr("Доступ к клавиатуре отключён в предпросмотре. Войдите в KUON, чтобы включить жесты Win.",
                    "Keyboard access is disabled in preview. Sign in to KUON to enable Win gestures.")
            : Prefs.tr("Удержание от 400 мс показывает сочетания до отпускания Win. Нужен доступ на чтение к клавиатуре через evdev. KUON не захватывает ввод, не сохраняет и не передаёт нажатия.",
                    "Hold Win for 400 ms to see shortcuts until release. Requires read access to the keyboard via evdev. KUON never grabs input, saves or sends keystrokes.")
    }
    Note {
        visible: !!text; color: Theme.rose
        text: !page.gestures || Prefs.preview || WinKey.listening ? ""
            : WinKey.status === "denied" ? Prefs.tr("Нет прав на чтение клавиатуры. Права не менялись. Для Пуска используйте Win+A.",
                    "Keyboard read access denied. Permissions are unchanged. Use Win+A for Start.")
            : WinKey.status === "missing" ? Prefs.tr("Клавиатура не найдена. Пуск открывается по Win+A.",
                    "No keyboard detected. Use Win+A for Start.")
            : WinKey.status === "session" ? Prefs.tr("Не удалось подтвердить активный сеанс KUON. Используйте Win+A.",
                    "Could not verify the active KUON session. Use Win+A.")
            : Prefs.tr("Жесты приостановлены. Пуск открывается по Win+A.", "Gestures paused. Use Win+A for Start.")
    }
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
        visible: Prefs.remappedV
        text: Prefs.mod + "+V " + Prefs.tr("сохраняет ваше действие. Историю можно открыть в разделе «Система → Буфер обмена».",
            "keeps your custom action. Open history from System → Clipboard.")
        color: Theme.rose
    }
    Note {
        visible: Prefs.remappedE
        text: Prefs.mod + "+E " + Prefs.tr("сохраняет ваше действие. Файлы доступны в Пуске.",
            "keeps your custom action. Files is available in Start.")
        color: Theme.rose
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
        label: Prefs.tr("Все сочетания клавиш", "All keyboard shortcuts")
        hint: Prefs.mod + "+F1"
        onClicked: Ui.toggle("keys", Ui.output)
    }
}
