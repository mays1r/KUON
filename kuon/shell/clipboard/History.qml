pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"
import "../theme"
import "History.js" as Filter

Frame {
    id: panel
    property bool clearing: false
    readonly property var matches: Filter.matching(ClipHistory.entries, field.text)
    readonly property var current: matches[list.currentIndex]
    readonly property bool compact: height < 394
    readonly property string pauseLabel: ClipHistory.paused ? Prefs.tr("Продолжить", "Resume") : Prefs.tr("Пауза", "Pause")

    function target() {
        if (ClipHistory.enabled) field.forceActiveFocus();
        else enable.forceActiveFocus();
    }
    function move(delta) {
        if (!matches.length) return;
        list.currentIndex = (list.currentIndex + delta + matches.length) % matches.length;
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }
    function pin(item) {
        ClipHistory.pin(item);
        list.currentIndex = matches.findIndex(e => e.serial === item.serial);
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
        field.forceActiveFocus();
    }
    function discard(item) {
        const index = list.currentIndex;
        ClipHistory.remove(item);
        list.currentIndex = Math.min(index, matches.length - 1);
        field.forceActiveFocus();
    }
    onMatchesChanged: {
        list.currentIndex = matches.length ? 0 : -1;
        list.positionViewAtBeginning();
    }
    Component.onCompleted: target()
    Connections {
        target: ClipHistory
        function onEnabledChanged() { Qt.callLater(panel.target); }
    }
    Keys.onEscapePressed: Ui.close()

    Icon { x: 19; y: 20; name: "copy"; ink: Theme.rose; size: 23 }
    Label {
        x: 53; y: 15; height: 32
        text: Prefs.tr("Буфер обмена", "Clipboard")
        font.pixelSize: 20; font.weight: Font.Bold
    }
    Meta {
        x: 222; y: 18; height: 28; color: Theme.rose
        text: ClipHistory.enabled ? String(ClipHistory.entries.length).padStart(2, "0") + " / 50" : "KUON"
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 13
        y: 14; spacing: 3
        Action {
            visible: ClipHistory.enabled; icon: ClipHistory.paused ? "play" : "pause"
            label: panel.pauseLabel; selected: ClipHistory.paused
            enabled: !Personal.busy
            onClicked: ClipHistory.setMode(ClipHistory.paused ? "on" : "paused")
        }
        Action {
            icon: "settings"; description: Prefs.tr("Настройки", "Settings")
            onClicked: Ui.settings("clipboard")
        }
        Action {
            icon: "close"; description: Prefs.tr("Закрыть", "Close")
            onClicked: Ui.close()
        }
    }
    Column {
        x: 21; y: 62; width: parent.width - 42; spacing: 13
        visible: !ClipHistory.enabled
        Rectangle { height: 1; width: parent.width; color: Theme.line }
        Note {
            color: Theme.ivory; font.pixelSize: 15
            text: Prefs.tr("Запоминать скопированный текст на этом устройстве?",
                "Remember copied text on this device?")
        }
        Note {
            text: Prefs.tr("До 50 записей в памяти до выхода из сеанса. Помеченные секреты пропускаются. Если приложение не помечает пароли, перед копированием включите паузу.",
                "Up to 50 entries in memory until sign-out. Marked secrets are skipped. Pause before copying passwords if your app does not mark them.")
        }
        Action {
            id: enable
            icon: "check"; height: 40; idle: Theme.selected
            enabled: Personal.loaded && !Personal.busy
            label: Prefs.tr("Включить историю", "Enable history")
            onClicked: ClipHistory.setMode("on")
        }
        Note {
            visible: Personal.failed && Personal.action === "clipboard"
            color: Theme.rose; text: Personal.message
        }
    }
    Rectangle {
        id: search
        visible: ClipHistory.enabled
        x: 16; y: 61; width: parent.width - 32; height: panel.compact ? 36 : 41
        color: Theme.card; radius: 3; topRightRadius: 9
        border.color: field.activeFocus ? Theme.dim : Theme.line
        Icon {
            x: 12; anchors.verticalCenter: parent.verticalCenter
            name: "search"; ink: Theme.rose
        }
        Label {
            x: field.x; width: field.width; anchors.verticalCenter: parent.verticalCenter
            visible: !field.text && !field.preeditText
            text: Prefs.tr("Поиск в истории…", "Search history…"); color: Theme.muted
        }
        TextInput {
            id: field
            x: 41; width: parent.width - 80; anchors.verticalCenter: parent.verticalCenter
            clip: true; color: Theme.text; font.family: Theme.sans; font.pixelSize: 14
            selectionColor: Theme.crimson; selectedTextColor: Theme.ivory
            maximumLength: 160; inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
            Keys.onUpPressed: panel.move(-1)
            Keys.onDownPressed: panel.move(1)
            Keys.onReturnPressed: ClipHistory.choose(panel.current)
            Keys.onEnterPressed: ClipHistory.choose(panel.current)
            Keys.onPressed: event => {
                if (!panel.current) return;
                const ctrl = event.modifiers & Qt.ControlModifier;
                if (ctrl && [Qt.Key_P, "З".charCodeAt(0)].includes(event.key)) panel.pin(panel.current);
                else if (event.key === Qt.Key_Delete && (ctrl || !text)) panel.discard(panel.current);
                else return;
                event.accepted = true;
            }
        }
        Action {
            visible: field.text.length > 0; icon: "close"; iconSize: 14
            description: Prefs.tr("Сбросить поиск", "Reset search")
            anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
            onClicked: { field.clear(); field.forceActiveFocus(); }
        }
    }
    Meta {
        id: status
        visible: ClipHistory.enabled
        x: 19; y: search.y + search.height; height: panel.compact ? 26 : 32; width: parent.width - 38
        color: ClipHistory.ready ? Theme.muted : Theme.rose
        font.pixelSize: 11; font.letterSpacing: 0.8
        text: ClipHistory.paused ? Prefs.tr("НА ПАУЗЕ  /  новые записи не добавляются", "PAUSED  /  no new entries")
            : ClipHistory.failed ? Prefs.tr("Нет доступа к буферу Wayland", "Wayland clipboard unavailable")
            : !ClipHistory.ready ? Prefs.tr("Подключение…", "Connecting…")
            : Prefs.tr("ТЕКУЩИЙ СЕАНС", "CURRENT SESSION") + "    /    Ctrl+P  " + Prefs.tr("закрепить", "pin")
    }
    ListView {
        id: list
        visible: ClipHistory.enabled
        x: 16; y: status.y + status.height; width: parent.width - 32
        height: Math.max(0, bottomStrip.y - y - 6)
        clip: true; spacing: 3; reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        model: panel.matches
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            width: list.width; height: panel.compact ? 38 : 43; radius: 3; topRightRadius: 7
            color: ListView.isCurrentItem ? Theme.selected : copy.hovered ? Theme.hover : Theme.card
            Rectangle {
                width: 2; height: parent.height - 8; y: 4
                color: row.ListView.isCurrentItem ? Theme.rose : Theme.line
            }
            Action {
                id: pin
                x: 6; anchors.verticalCenter: parent.verticalCenter
                icon: "pin"; iconSize: 16
                ink: row.modelData.pinned ? Theme.rose : (hovered ? Theme.ivory : Theme.dim)
                selected: row.modelData.pinned
                description: row.modelData.pinned ? Prefs.tr("Открепить", "Unpin") : Prefs.tr("Закрепить", "Pin")
                onClicked: panel.pin(row.modelData)
            }
            Hit {
                id: copy
                x: 42; width: parent.width - 83; height: parent.height
                description: Prefs.tr("Скопировать", "Copy")
                onClicked: ClipHistory.choose(row.modelData)
                Label {
                    x: 6; width: parent.width - 12; height: parent.height
                    text: row.modelData.text.slice(0, 220).replace(/\s+/g, " ").trim()
                }
            }
            Action {
                anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                icon: "close"; iconSize: 15; ink: hovered ? Theme.rose : Theme.muted
                description: Prefs.tr("Удалить запись", "Remove entry")
                onClicked: panel.discard(row.modelData)
            }
        }
    }
    ScrollMark {
        view: list
        anchors { top: list.top; bottom: list.bottom; left: list.right; leftMargin: 5 }
    }
    Label {
        x: 24; width: parent.width - 48; y: list.y; height: list.height
        visible: ClipHistory.enabled && !list.count
        horizontalAlignment: Text.AlignHCenter; color: Theme.muted
        text: field.text ? Prefs.tr("Совпадений нет", "No matches")
            : ClipHistory.paused || ClipHistory.failed ? Prefs.tr("История пуста", "History is empty")
            : Prefs.tr("Скопируйте текст, и он появится здесь", "Copy text to see it here")
    }
    Item {
        id: bottomStrip
        x: 16; y: parent.height - 51; width: parent.width - 32; height: 48
        visible: ClipHistory.enabled
        Rectangle { width: parent.width; height: 1; color: Theme.line }
        Meta {
            x: 3; width: parent.width - actions.width - 10; height: parent.height
            text: panel.clearing ? Prefs.tr("Удалить и закреплённые?", "Clear pins too?")
                : Prefs.tr("↑↓ выбор   Enter копировать   Ctrl+V вставить", "↑↓ select   Enter copy   Ctrl+V paste")
            font.pixelSize: 11
        }
        Row {
            id: actions
            visible: ClipHistory.entries.length > 0; spacing: 4
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            Action {
                label: panel.clearing ? Prefs.tr("Удалить всё", "Clear all") : Prefs.tr("Очистить", "Clear")
                ink: Theme.rose
                onClicked: {
                    if (panel.clearing) { ClipHistory.clearAll(); field.clear(); field.forceActiveFocus(); }
                    panel.clearing = !panel.clearing;
                }
            }
            Action {
                visible: panel.clearing; label: Prefs.tr("Отмена", "Cancel")
                onClicked: { panel.clearing = false; field.forceActiveFocus(); }
            }
        }
    }
}
