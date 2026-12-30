pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    readonly property bool startup: Ui.route === "startup"
    readonly property var matches: Apps.matches(find.text)
    readonly property var enabledIds: startup ? Prefs.desktop.startup : Apps.pins
    readonly property var gone: enabledIds.filter(id => !Apps.all.some(a => a.id === id))
    spacing: 11

    function toggle(id) {
        const next = enabledIds.includes(id) ? enabledIds.filter(v => v !== id) : enabledIds.concat([id]);
        if (startup) Personal.request("startup", next);
        else Prefs.change("favorites", next);
    }
    function step(delta) {
        if (list.count) {
            list.currentIndex = (list.currentIndex + delta + list.count) % list.count;
            list.positionViewAtIndex(list.currentIndex, ListView.Contain);
        }
    }
    function activate() {
        const app = matches[list.currentIndex];
        if (app) {
            if (startup) toggle(app.id);
            else Apps.launch(app);
        }
    }
    Heading {
        width: parent.width
        text: page.startup ? Prefs.tr("При входе в KUON", "At KUON login") : Prefs.tr("Приложения", "Applications")
        hint: page.startup ? page.enabledIds.length + " / 32" : "★  " + page.enabledIds.length + " / 8"
    }
    Field {
        id: find
        width: parent.width
        hint: Prefs.tr("Название или команда", "Name or executable")
        onTextChanged: list.currentIndex = 0
        onDismissed: { if (text) text = ""; else Ui.close(); }
        onAccept: page.activate()
        onMove: delta => page.step(delta)
    }
    Item {
        width: parent.width; height: 282
        ListView {
            id: list
            anchors.fill: parent; anchors.rightMargin: 8
            clip: true
            model: page.matches
            spacing: 3
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            activeFocusOnTab: true
            Keys.onReturnPressed: page.activate()
            Keys.onEnterPressed: page.activate()
            Keys.onSpacePressed: if (page.matches[currentIndex]) page.toggle(page.matches[currentIndex].id)
            Keys.onUpPressed: page.step(-1)
            Keys.onDownPressed: page.step(1)
            delegate: Hit {
                id: app
                required property var modelData
                required property int index
                width: list.width; height: 43
                readonly property bool on: page.enabledIds.includes(modelData.id)
                activeFocusOnTab: false
                selected: index === list.currentIndex
                border.color: selected && list.activeFocus ? Theme.rose : "transparent"
                description: modelData.name
                onClicked: { list.currentIndex = index; page.activate(); }
                AppIcon {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    icon: app.modelData.icon; size: 23
                }
                Label {
                    x: 46; width: parent.width - 102
                    anchors.verticalCenter: parent.verticalCenter
                    text: app.modelData.name; font.pixelSize: 13
                }
                Action {
                    anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                    activeFocusOnTab: false
                    description: page.startup ? Prefs.tr("Автозапуск", "Startup") : Prefs.tr("Закрепить", "Pin")
                    icon: page.startup ? (app.on ? "check" : "power") : "pin"
                    selected: app.on
                    enabled: app.on || page.enabledIds.length < (page.startup ? 32 : 8)
                    ink: app.on ? Theme.rose : Theme.muted
                    onClicked: { list.currentIndex = app.index; page.toggle(app.modelData.id); }
                }
            }
            Note { visible: !list.count; text: Prefs.tr("Приложения не найдены", "No applications found") }
        }
        ScrollMark { view: list; anchors { right: parent.right; top: list.top; bottom: list.bottom } }
    }
    Note {
        text: page.startup ? Prefs.tr("Пробел — включить или отключить автозапуск.", "Space toggles startup for the selected app.")
                           : Prefs.tr("Enter — открыть. Пробел — закрепить или открепить.", "Enter launches the app. Space pins or unpins it.")
    }
    Repeater {
        model: page.gone
        Action {
            required property string modelData
            label: modelData; hint: Prefs.tr("Удалить запись", "Remove missing app")
            width: parent.width; icon: "close"
            onClicked: page.toggle(modelData)
        }
    }
}
