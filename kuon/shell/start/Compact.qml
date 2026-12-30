pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Frame {
    id: menu
    readonly property bool tight: height < 470
    readonly property var apps: Apps.matches(query.text)
    readonly property var pins: query.text.trim() ? [] : Apps.favorites
    readonly property int count: pins.length + apps.length
    property int position: 0
    readonly property bool navigating: query.input.activeFocus && !power.shown

    function reset() {
        power.reset();
        query.text = "";
        position = 0;
        pinned.positionViewAtBeginning();
        all.positionViewAtBeginning();
        query.begin();
    }
    function move(delta) {
        if (!count) return;
        position = (position + count + delta) % count;
        if (position < pins.length) pinned.positionViewAtIndex(position, ListView.Contain);
        else all.positionViewAtIndex(position - pins.length, ListView.Contain);
    }
    function launch() {
        Apps.launch(position < pins.length ? pins[position] : apps[position - pins.length]);
    }
    onCountChanged: if (position >= count) position = 0
    Keys.onPressed: event => {
        if (power.shown) {
            power.handle(event.key === Qt.Key_Space ? Qt.Key_Return : event.key);
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            Ui.close();
            event.accepted = true;
        }
    }

    Field {
        id: query
        x: 14; y: 15; width: parent.width - 28
        height: menu.tight ? 38 : 44
        hint: Prefs.tr("Найти приложение", "Find an application")
        onTextChanged: { menu.position = 0; all.positionViewAtBeginning(); }
        onAccept: menu.launch()
        onMove: delta => menu.move(delta)
        onDismissed: Ui.close()
        horizontalKeys: true
    }
    Item {
        id: favorites
        anchors { top: query.bottom; topMargin: menu.pins.length ? 13 : 0; left: query.left; right: query.right }
        visible: !!menu.pins.length
        height: !visible ? 0 : menu.tight ? 84 : 104
        Meta {
            x: 2
            text: Prefs.tr("ЗАКРЕПЛЕНО", "PINNED")
            font.letterSpacing: 1.4; font.pixelSize: 11; color: Theme.rose
        }
        Action {
            visible: menu.pins.length > 4
            anchors.right: parent.right
            y: -7; height: 26; width: 30
            description: Prefs.tr("Следующие", "More pins")
            icon: "arrow"; iconSize: 15
            onClicked: {
                menu.position = pinned.contentX > 0 ? 0 : 4;
                pinned.positionViewAtIndex(menu.position, ListView.Beginning);
                query.begin();
            }
        }
        ListView {
            id: pinned
            anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 22; bottom: parent.bottom }
            orientation: ListView.Horizontal
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            clip: true; spacing: 5
            model: menu.pins
            currentIndex: menu.position < count ? menu.position : -1
            delegate: Hit {
                id: favorite
                required property var modelData
                required property int index
                width: Math.floor((pinned.width - 15) / 4); height: pinned.height
                activeFocusOnTab: false
                description: modelData.name
                idle: Theme.card
                selected: menu.navigating && menu.position === index
                border.color: selected ? Theme.rose : Theme.edge
                onClicked: Apps.launch(modelData)
                AppIcon {
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: menu.tight ? 7 : 14 }
                    icon: favorite.modelData.icon; size: menu.tight ? 25 : 31
                }
                Label {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: menu.tight ? 8 : 12 }
                    width: parent.width - 10
                    horizontalAlignment: Text.AlignHCenter
                    text: favorite.description; font.pixelSize: 12
                    color: favorite.selected ? Theme.glow : Theme.text
                }
            }
        }
    }
    Item {
        id: caption
        anchors { top: favorites.bottom; left: query.left; right: query.right }
        height: menu.tight ? 33 : 41
        Meta {
            x: 2; anchors.verticalCenter: parent.verticalCenter
            text: query.text ? Prefs.tr("НАЙДЕНО", "MATCHES") : Prefs.tr("ВСЕ ПРИЛОЖЕНИЯ", "ALL APPLICATIONS")
            font.letterSpacing: 1.4; font.pixelSize: 11; color: Theme.rose
        }
        Meta {
            anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 4 }
            text: String(menu.apps.length).padStart(2, "0")
        }
    }
    ListView {
        id: all
        clip: true
        anchors { top: caption.bottom; bottom: line.top; bottomMargin: 10; left: query.left; right: query.right; rightMargin: 7 }
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0; spacing: 2
        model: menu.apps
        currentIndex: menu.position < menu.pins.length ? -1 : menu.position - menu.pins.length
        delegate: ApplicationRow {
            required property var modelData
            required property int index
            activeFocusOnTab: false
            app: modelData; showPin: true
            width: all.width; height: menu.tight ? 37 : 41
            selected: menu.navigating && all.currentIndex === index
            border.color: selected ? Theme.rose : "transparent"
            onClicked: Apps.launch(app)
        }
        Note { visible: !all.count; text: Prefs.tr("Приложения не найдены", "No matching applications") }
    }
    ScrollMark { anchors { right: query.right; top: all.top; bottom: all.bottom } view: all }
    Rectangle {
        id: line
        anchors { bottom: parent.bottom; bottomMargin: 57; left: query.left; right: query.right }
        color: Theme.line; height: 1
    }
    Row {
        anchors { left: query.left; bottom: parent.bottom; bottomMargin: 11 }
        spacing: 5
        Action {
            icon: "settings"; label: Prefs.tr("Настройки", "Settings")
            onClicked: Ui.settings("display")
        }
        Action {
            icon: "folder"; label: Prefs.tr("Файлы", "Files")
            onClicked: Apps.openDefault("files")
        }
    }
    Action {
        anchors { right: query.right; bottom: parent.bottom; bottomMargin: 11 }
        description: Prefs.tr("Питание", "Power")
        icon: "power"; width: 39; idle: Theme.raised; ink: Theme.rose
        onClicked: { menu.forceActiveFocus(); power.open(); }
    }
    Power {
        id: power
        anchors.fill: parent
        onShownChanged: if (!shown && menu.visible) query.begin()
    }
}
