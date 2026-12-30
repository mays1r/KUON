pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import "../theme"
import "../services"
import "../components"

Column {
    id: page
    property var history: null
    spacing: 12
    Process {
        id: reader
        running: true
        command: [...SystemInfo.args, "notifications"]
        stdout: StdioCollector {
            onStreamFinished: {
                page.history = JSON.parse(text || "null");
                SystemInfo.inbox = !!page.history;
            }
        }
    }
    Heading { width: parent.width; text: Prefs.tr("Уведомления", "Notifications"); hint: "MAKO" }
    Action {
        icon: "update"; enabled: !reader.running; label: Prefs.tr("Обновить", "Refresh")
        onClicked: reader.running = true
    }
    Note {
        visible: !reader.running && !page.history?.length
        text: page.history ? Prefs.tr("Нет уведомлений", "No notifications") : Prefs.tr("История недоступна", "History unavailable")
    }
    Repeater {
        model: page.history || []
        Column {
            required property var modelData
            width: parent.width; spacing: 5
            Rectangle { width: parent.width; height: 1; color: Theme.edge }
            Note { text: parent.modelData.app; color: Theme.rose; visible: !!text }
            Note { text: parent.modelData.title; color: Theme.text; font.weight: Font.DemiBold }
            Note { text: parent.modelData.body; visible: !!text }
        }
    }
}
