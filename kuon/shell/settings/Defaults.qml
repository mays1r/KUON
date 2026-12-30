pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 12
    property bool all: false
    Heading { width: parent.width; text: Prefs.tr("Команды KUON", "KUON commands") }
    Repeater {
        model: [
            {key:"browser", title:Prefs.tr("Браузер", "Browser"), type:"WebBrowser"},
            {key:"terminal", title:Prefs.tr("Терминал", "Terminal"), type:"TerminalEmulator"},
            {key:"files", title:Prefs.tr("Файловый менеджер", "File manager"), type:"FileManager"}
        ]
        Column {
            id: role
            required property var modelData
            readonly property string choice: Prefs.desktop[modelData.key]
            readonly property bool missing: !!choice && !Apps.all.some(a => a.id === choice)
            readonly property var apps: Apps.all.filter(a => page.all || a.categories.includes(modelData.type) || a.id === choice)
            readonly property var ids: [""].concat(apps.map(a => a.id))
            width: parent.width; spacing: 5
            Picker {
                title: role.modelData.title
                labels: [role.modelData.key === "terminal" ? "Foot  /  KUON" : Prefs.tr("Автовыбор", "Automatic")].concat(role.apps.map(a => a.name))
                index: role.ids.indexOf(role.choice)
                onChange: i => Personal.request(role.modelData.key, role.ids[i])
            }
            Note {
                visible: role.missing || !role.apps.length
                color: Theme.rose
                text: role.missing ? Prefs.tr("Приложение удалено. Выберите другое.", "Application missing. Choose another.")
                     : Prefs.tr("Нет подходящих программ. Проверьте общий список.", "No matches. Check the full list.")
            }
        }
    }
    Toggle {
        width: parent.width; title: Prefs.tr("Показать все приложения для выбора", "Include all apps in the pickers")
        checked: page.all
        onClicked: page.all = !page.all
    }
    Note {
        text: Prefs.tr("Стрелки переключают приложения. Терминал Foot остаётся запасным вариантом для Win+Enter.",
                       "Use arrows to change the app. Foot remains the fallback for Win+Enter.")
    }
}
