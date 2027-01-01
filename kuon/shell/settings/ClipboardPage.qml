pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"
import "../theme"

Column {
    id: page
    spacing: 13
    property bool clearing: false
    Heading {
        width: parent.width
        text: Prefs.tr("Буфер обмена", "Clipboard")
        hint: Prefs.remappedV ? "" : Prefs.mod + "+V"
    }
    Toggle {
        width: parent.width
        enabled: Personal.loaded && !Personal.busy
        title: Prefs.tr("История текста на этом устройстве", "Text history on this device")
        checked: ClipHistory.enabled
        onClicked: { page.clearing = false; ClipHistory.setMode(checked ? "off" : "on"); }
    }
    Note {
        text: Prefs.tr("До 50 записей по 64 КиБ в памяти сеанса, включая закреплённые. Выход или отключение истории удаляет их. В резервные копии история не попадает.",
            "Up to 50 entries of 64 KiB each, including pins. Stored in session memory only, cleared on sign-out or disable and excluded from backups.")
    }
    Note {
        text: Prefs.tr("Приложения могут не пометить пароль как секретный. Перед копированием личных данных поставьте историю на паузу. Уже скопированный текст при возобновлении не читается.",
            "Apps may leave passwords unmarked. Pause history before copying private data. Existing clipboard text is skipped when you resume.")
        color: Theme.ivory
    }
    Toggle {
        visible: ClipHistory.enabled
        width: parent.width
        enabled: !Personal.busy
        title: Prefs.tr("Приостановить запись", "Pause recording")
        checked: ClipHistory.paused
        onClicked: ClipHistory.setMode(checked ? "on" : "paused")
    }
    Note {
        visible: ClipHistory.failed
        text: Prefs.tr("Нет доступа к событиям буфера Wayland. Проверьте сеанс KUON и включите историю снова.",
            "Wayland clipboard events unavailable. Check your KUON session and re-enable history.")
        color: Theme.rose
    }
    Action {
        visible: ClipHistory.enabled
        width: parent.width; height: 42; icon: "copy"; idle: Theme.layer
        label: Prefs.tr("Открыть историю", "Open history")
        hint: ClipHistory.entries.length + " / 50"
        onClicked: Ui.toggle("clipboard", Ui.output)
    }
    Action {
        visible: ClipHistory.entries.length > 0 && !page.clearing
        width: parent.width; height: 42; icon: "close"; idle: Theme.layer
        label: Prefs.tr("Очистить историю", "Clear history")
        onClicked: page.clearing = true
    }
    Note {
        visible: page.clearing
        text: Prefs.tr("Удалить все записи, включая закреплённые? Системный буфер останется без изменений.",
            "Remove all entries, including pins? The system clipboard will be unchanged.")
    }
    Row {
        visible: page.clearing
        spacing: 8
        Action {
            label: Prefs.tr("Удалить всё", "Clear all"); idle: Theme.selected
            onClicked: { ClipHistory.clearAll(); page.clearing = false; }
        }
        Action { label: Prefs.tr("Отмена", "Cancel"); onClicked: page.clearing = false }
    }
}
