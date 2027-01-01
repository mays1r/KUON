pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import "../components"
import "../theme"
import "../services"

Item {
    id: picker
    required property bool exporting
    property string picked: ""
    signal cancel()
    signal accepted(string path)
    implicitHeight: 358
    property url location: Profiles.home
    readonly property string path: {
        try { return decodeURIComponent(location.toString().replace(/^file:\/\//, "")); }
        catch (e) { return ""; }
    }
    function enter(url) {
        picked = "";
        location = url;
        list.currentIndex = 0;
        list.positionViewAtBeginning();
    }
    function choose(i) {
        if (i < 0 || i >= files.count) return;
        list.currentIndex = i;
        if (files.isFolder(i)) enter(files.get(i, "fileUrl"));
        else picked = files.get(i, "filePath");
    }
    Component.onCompleted: forceActiveFocus()
    Keys.onEscapePressed: cancel()
    Keys.onUpPressed: list.decrementCurrentIndex()
    Keys.onDownPressed: list.incrementCurrentIndex()
    Keys.onReturnPressed: choose(list.currentIndex)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_End || event.key === Qt.Key_Home) {
            list.currentIndex = event.key === Qt.Key_End ? list.count - 1 : 0;
            event.accepted = true;
        } else if (event.key === Qt.Key_Backspace && up.enabled) {
            enter(files.parentFolder);
            event.accepted = true;
        }
    }
    FolderListModel {
        id: files
        folder: picker.location
        showFiles: !picker.exporting
        showDirsFirst: true
        showDotAndDotDot: false
        caseSensitive: false
        nameFilters: ["*.zip"]
    }
    Heading {
        width: parent.width
        text: picker.exporting ? Prefs.tr("Папка для экспорта", "Export folder") : Prefs.tr("Импорт копии", "Import backup")
        hint: "ZIP"
    }
    Action {
        id: up
        y: 40; icon: "chevron"; idle: Theme.raised
        description: Prefs.tr("На уровень выше", "Parent folder")
        enabled: !!files.parentFolder.toString() && (!Prefs.preview || picker.location.toString() !== Profiles.home)
        onClicked: picker.enter(files.parentFolder)
    }
    Action {
        id: home
        anchors { left: up.right; leftMargin: 5; top: up.top }
        icon: "home"; idle: Theme.raised
        description: Prefs.tr("Домашняя папка", "Home folder")
        onClicked: picker.enter(Profiles.home)
    }
    Meta {
        anchors { left: home.right; right: parent.right; verticalCenter: up.verticalCenter; leftMargin: 9 }
        text: picker.path
        elide: Text.ElideLeft
    }
    ListView {
        id: list
        anchors { top: up.bottom; topMargin: 10; bottom: bar.top; bottomMargin: 12; left: parent.left; right: parent.right; rightMargin: 10 }
        clip: true; spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: files
        onCurrentIndexChanged: {
            picker.picked = "";
            if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain);
        }
        delegate: Action {
            id: entry
            required property int index
            required property string fileName
            required property bool fileIsDir
            width: list.width; height: 36
            icon: fileIsDir ? "folder" : "archive"
            label: fileName
            hint: fileIsDir ? "›" : "ZIP"
            selected: list.currentIndex === index
            border.color: selected && picker.picked ? Theme.tint : "transparent"
            onClicked: picker.choose(index)
        }
        Note {
            visible: !list.count
            text: picker.exporting ? Prefs.tr("Здесь нет вложенных папок.", "There are no subfolders here.")
                                   : Prefs.tr("Нет ZIP-архивов.", "No ZIP files here.")
        }
    }
    ScrollMark { anchors { left: list.right; top: list.top; bottom: list.bottom } view: list }
    Row {
        id: bar
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        spacing: 8
        Action {
            width: Math.floor((bar.width - 8) * .36); height: 40; idle: Theme.raised
            label: Prefs.tr("Отмена", "Cancel")
            onClicked: picker.cancel()
        }
        Action {
            width: Math.floor((bar.width - 8) * .64); height: 40; idle: Theme.shadow
            icon: "check"
            label: picker.exporting ? Prefs.tr("Экспортировать сюда", "Export here") : Prefs.tr("Проверить архив", "Check archive")
            enabled: !!(picker.exporting ? picker.path : picker.picked)
            onClicked: picker.accepted(picker.exporting ? picker.path : picker.picked)
        }
    }
}
