pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../services"
import "../components"

Frame {
    id: search
    readonly property var results: visible ? Apps.matches(field.text) : []
    readonly property bool compact: height < 330

    function releaseFocus() { field.focus = false; }

    function seed(text) {
        field.insert(0, text);
        field.cursorPosition = text.length;
    }

    function reset() {
        field.clear();
        list.currentIndex = results.length ? 0 : -1;
        list.positionViewAtBeginning();
        field.forceActiveFocus();
    }

    function move(delta) {
        if (!results.length) return;
        list.currentIndex = (list.currentIndex + delta + results.length) % results.length;
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    function launch() {
        if (list.currentIndex >= 0)
            Apps.launch(results[list.currentIndex]);
    }

    onResultsChanged: {
        list.currentIndex = results.length ? 0 : -1;
        list.positionViewAtBeginning();
    }

    Rectangle {
        id: box
        x: 16; y: 16
        width: parent.width - 32
        height: 48
        color: Theme.classic ? "#19151b" : Theme.card
        border.color: field.activeFocus ? Theme.dim : Theme.line
        radius: 3
        topRightRadius: 10
        bottomLeftRadius: 10
        Icon {
            x: 14; size: 21
            anchors.verticalCenter: parent.verticalCenter
            name: "search"
            ink: Theme.rose
        }
        Label {
            x: field.x; width: field.width
            anchors.verticalCenter: parent.verticalCenter
            text: Prefs.tr("Поиск приложений…", "Find an application…")
            font.pixelSize: 16; color: Theme.muted
            visible: !field.text && !field.preeditText
        }
        TextInput {
            id: field
            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 46; right: clear.left; rightMargin: 8 }
            clip: true
            font.family: Theme.sans
            font.pixelSize: 16
            color: Theme.text
            selectionColor: Theme.crimson
            selectedTextColor: Theme.text
            selectByMouse: true
            maximumLength: 256
            Keys.onUpPressed: search.move(-1)
            Keys.onDownPressed: search.move(1)
            Keys.onReturnPressed: search.launch()
            Keys.onEnterPressed: search.launch()
            Keys.onEscapePressed: Ui.close()
        }
        Action {
            id: clear
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            icon: "close"; iconSize: 16
            description: Prefs.tr("Закрыть", "Close")
            ink: Theme.muted
            onClicked: Ui.close()
        }
    }
    Item {
        id: caption
        anchors { top: box.bottom; left: box.left; right: box.right }
        height: 36
        Meta {
            x: 4; anchors.verticalCenter: parent.verticalCenter
            text: Prefs.tr("ПРИЛОЖЕНИЯ", "APPLICATIONS")
            font.letterSpacing: 1.4
        }
        Meta {
            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            text: String(search.results.length).padStart(2, "0")
            color: Theme.rose
        }
    }
    ListView {
        id: list
        anchors { left: box.left; top: caption.bottom; right: box.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 16 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        model: search.results
        spacing: 2
        delegate: ApplicationRow {
            required property int index
            required property var modelData
            app: modelData
            width: list.width
            height: 40
            visible: y + height / 2 >= list.contentY && y + height / 2 < list.contentY + list.height
            selected: list.currentIndex === index
            activeFocusOnTab: false
            onClicked: Apps.launch(modelData)
        }
    }
    ScrollMark { anchors { right: box.right; top: list.top; bottom: list.bottom } view: list }
    Label {
        anchors.centerIn: list
        visible: !search.results.length
        color: Theme.muted
        text: !Apps.loaded ? Prefs.tr("Чтение каталога…", "Reading catalog…")
                           : Prefs.tr("Ничего не найдено", "No applications found")
    }
}
