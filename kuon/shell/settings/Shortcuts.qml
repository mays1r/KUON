pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"
import "Bindings.js" as Bindings

Frame {
    id: help
    property int group: 0
    readonly property var tabs: [
        Prefs.tr("Основные", "Basics"), Prefs.tr("Окна", "Windows"), Prefs.tr("Столы", "Desktops"),
        Prefs.tr("Раскладка окон", "Tiling"), Prefs.tr("Система", "System")
    ]
    readonly property var groups: [
        ["start", "search", "files", "clipboard", "browser", "terminal", "settings", "keys", "nimb", "language", "overview"],
        ["nextwindow", "prevwindow", "nextapp", "prevapp", "close", "floating", "floatfocus", "fullscreen", "maximize"],
        ["workspace", "send", "previous", "prevworkspace", "nextworkspace", "moveprev", "movenext"],
        ["left", "right", "up", "down", "moveleft", "moveright", "moveup", "movedown",
         "half", "preset", "narrower", "wider", "center", "joinleft", "joinright"],
        ["volup", "voldown", "mute", "play", "prev", "next", "brighter", "dimmer", "shot", "screen", "help", "exit"]
    ]
    function available(key) {
        if (["brighter", "dimmer"].includes(key)) return !!SystemInfo.light;
        if (["volup", "voldown", "mute"].includes(key)) return !!Media.audio;
        if (key === "play") return !!Media.player?.canTogglePlaying;
        if (key === "prev") return !!Media.player?.canGoPrevious;
        if (key === "next") return !!Media.player?.canGoNext;
        return true;
    }
    readonly property var rows: groups[group].filter(key => available(key))
        .map(key => SystemInfo.keys.find(k => k.key === key)).filter(Boolean)
    function reset() {
        group = 0;
        list.positionViewAtBeginning();
        forceActiveFocus();
    }
    onGroupChanged: list.positionViewAtBeginning()
    Keys.onPressed: event => {
        const k = event.key;
        if (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            group = (group + tabs.length + (k === Qt.Key_Left || k === Qt.Key_Backtab ? -1 : 1)) % tabs.length;
        } else if (k === Qt.Key_Up || k === Qt.Key_Down) {
            list.contentY = Math.max(0, Math.min(list.contentHeight - list.height,
                                  list.contentY + list.rowHeight * (k === Qt.Key_Up ? -1 : 1)));
        } else if (k === Qt.Key_Escape) {
            Ui.close();
        } else return;
        event.accepted = true;
    }

    Icon { name: "keyboard"; ink: Theme.rose; x: 20; y: 19; size: 24 }
    Label {
        x: 56; y: 15; height: 32
        text: Prefs.tr("Сочетания клавиш", "Keyboard shortcuts")
        font.pixelSize: 21; font.weight: Font.Bold
    }
    Meta {
        anchors { right: close.left; rightMargin: 14 }
        y: 24; color: Theme.rose
        text: Prefs.preview ? Prefs.tr("Просмотр · Mod = Alt", "Preview · Mod = Alt") : "Mod = Win"
    }
    Action {
        id: close
        visible: !Ui.winHelp
        anchors { top: parent.top; right: parent.right; margins: 14 }
        icon: "close"; description: Prefs.tr("Закрыть", "Close")
        onClicked: Ui.close()
    }
    Row {
        id: strip
        x: 18; y: 59; spacing: 3
        width: parent.width - 36
        Repeater {
            model: help.tabs
            Hit {
                id: tab
                required property int index
                required property string modelData
                width: Math.floor((strip.width - 4 * strip.spacing) / help.tabs.length)
                height: 32
                selected: help.group === index
                description: modelData
                onClicked: { help.group = index; help.forceActiveFocus(); }
                Label {
                    anchors.centerIn: parent
                    text: tab.modelData
                    font.pixelSize: 12; font.weight: Font.DemiBold
                    color: tab.selected ? Theme.rose : Theme.text
                }
            }
        }
    }
    Rectangle {
        width: (strip.width - 4 * strip.spacing) / help.tabs.length - 6
        height: 2; y: 92; color: Theme.tint
        x: strip.x + 3 + help.group * (Math.floor(width + 6) + strip.spacing)
        Behavior on x { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
    }
    ListView {
        id: list
        readonly property real rowHeight: height / Math.max(1, Math.round(height / 32))
        anchors { top: strip.bottom; topMargin: 9; left: strip.left; right: strip.right; rightMargin: 9; bottom: navigation.top; bottomMargin: 7 }
        snapMode: ListView.SnapToItem
        boundsBehavior: Flickable.StopAtBounds
        model: help.rows
        clip: true
        delegate: Item {
            id: binding
            required property var modelData
            width: list.width
            height: list.rowHeight
            Label {
                x: 6; width: parent.width - hotkey.width - 24
                anchors.verticalCenter: parent.verticalCenter
                text: Bindings.label(binding.modelData.key, Prefs.ru)
                font.pixelSize: 13
            }
            Meta {
                id: hotkey
                anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                text: Bindings.display(binding.modelData.combos, Prefs.mod)
                color: Theme.rose
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.edge }
        }
    }
    ScrollMark { anchors { top: list.top; bottom: list.bottom; right: strip.right } view: list }
    Label {
        id: navigation
        anchors { left: strip.left; bottom: parent.bottom; bottomMargin: 15 }
        text: Ui.winHelp ? Prefs.tr("Отпустите Win, чтобы закрыть", "Release Win to close")
            : WinKey.listening ? Prefs.tr("Удерживайте Win для подсказки", "Hold Win for shortcuts")
            : WinKey.available ? Prefs.tr("Пуск при отпускании Win", "Release Win alone for Start")
            : Prefs.tr("Win без сочетания недоступен", "Win alone is unavailable")
        font.pixelSize: 12; color: Theme.muted
    }
    Meta {
        anchors { right: strip.right; verticalCenter: navigation.verticalCenter }
        text: Ui.winHelp ? Prefs.tr("Win+F1  Все сочетания", "Win+F1  All shortcuts")
            : Prefs.tr("← → группы    ↑ ↓ список    Esc закрыть", "← → groups    ↑ ↓ scroll    Esc close")
        font.pixelSize: 11
    }
}
