pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../components"
import "../theme"
import "../services"

Frame {
    id: menu
    readonly property bool compact: height < 523
    readonly property var actions: [
        {icon:"search", text:Prefs.tr("Поиск", "Search"), shortcut:Prefs.mod + "+Space"},
        {icon:"terminal", text:Prefs.tr("Терминал", "Terminal"), shortcut:Prefs.mod + "+Enter"},
        {icon:"settings", text:Prefs.tr("Настройки", "Settings"), shortcut:Prefs.mod + "+I"},
        {icon:"power", text:Prefs.tr("Завершение", "Power"), shortcut:""}
    ]
    property int actionIndex: -1

    function reset() {
        actionIndex = -1;
        programs.reset();
        power.reset();
        SystemInfo.refresh();
        forceActiveFocus();
    }

    function run(index) {
        switch (index) {
        case 0: Ui.open("search", Ui.output); break;
        case 1:
            Ui.close();
            Quickshell.execDetached([Prefs.base + "/bin/kuon-terminal"]);
            break;
        case 2: Ui.open("settings", Ui.output); break;
        case 3: power.open(); break;
        }
    }

    Keys.onPressed: event => {
        event.accepted = true;
        const k = event.key;
        if (power.visible) {
            power.handle(k);
        } else if (k === Qt.Key_Escape) {
            Ui.close();
        } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            actionIndex = actionIndex < 0 ? 0 : -1;
        } else if (k === Qt.Key_Up || k === Qt.Key_Down) {
            const d = k === Qt.Key_Up ? -1 : 1;
            if (actionIndex >= 0)
                actionIndex = (actionIndex + actions.length + d) % actions.length;
            else
                programs.move(d);
        } else if (k === Qt.Key_Left || k === Qt.Key_Right) {
            if (actionIndex >= 0)
                actionIndex = -1;
            else if (programs.selection < Apps.favorites.length && k === Qt.Key_Right
                     && programs.selection + 1 < Apps.favorites.length)
                programs.move(1);
            else if (k === Qt.Key_Left && programs.selection > 0)
                programs.move(-1);
            else
                actionIndex = 0;
        } else if (k === Qt.Key_Enter || k === Qt.Key_Return) {
            if (actionIndex >= 0) run(actionIndex);
            else programs.launch();
        } else {
            event.accepted = false;
        }
    }

    Identity {
        id: head
        x: 16; y: 16; width: parent.width - 32
        height: menu.compact ? 108 : 148
    }
    Programs {
        id: programs
        anchors { left: head.left; top: head.bottom; topMargin: 12; bottom: parent.bottom; bottomMargin: 16 }
        width: Math.floor((head.width - 12) * 0.63)
        navigating: menu.actionIndex < 0
    }
    Card {
        id: quick
        anchors { top: programs.top; left: programs.right; leftMargin: 12; right: head.right }
        height: menu.compact ? 178 : 210
        Heading {
            x: 12; y: 12; width: parent.width - 24
            text: Prefs.tr("Действия", "Shortcuts")
        }
        Column {
            x: 8; y: 50; width: parent.width - 16
            Repeater {
                model: menu.actions
                Action {
                    required property int index
                    required property var modelData
                    width: parent.width; height: menu.compact ? 30 : 37
                    inset: 8; icon: modelData.icon; label: modelData.text
                    hint: modelData.shortcut
                    selected: menu.actionIndex === index
                    ink: selected || hovered || index === 3 ? Theme.rose : Theme.text
                    onClicked: menu.run(index)
                }
            }
        }
    }

    OverviewCard {
        anchors { top: quick.bottom; topMargin: 12; left: quick.left; right: quick.right; bottom: programs.bottom }
    }

    Power {
        id: power
        anchors.fill: parent
    }
}
