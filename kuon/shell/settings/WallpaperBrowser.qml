pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import "../components"
import "../theme"
import "../services"

Item {
    id: browser
    signal back()
    signal chosen(string path)
    required property bool folderMode
    implicitHeight: 406
    // The model can finish an empty folder without notifying folder bindings.
    property url location: Prefs.homeUri
    readonly property string folderName: {
        const url = location.toString();
        if (!url.startsWith("file:///")) return "";
        try { return decodeURIComponent(url.slice(7)); }
        catch (e) { return ""; }
    }
    Component.onCompleted: forceActiveFocus()
    property string picked: ""
    property url picture
    function choose(path, url, directory) {
        if (directory) {
            picked = "";
            picture = "";
            location = url;
            list.currentIndex = 0;
            list.positionViewAtBeginning();
        } else {
            picked = path;
            picture = url;
        }
    }
    function openRow() {
        const i = list.currentIndex;
        if (i < 0 || i >= files.count) return;
        choose(files.get(i, "filePath"), files.get(i, "fileUrl"), files.isFolder(i));
    }
    FolderListModel {
        id: files
        folder: browser.location
        showDirsFirst: true
        showDotAndDotDot: false
        caseSensitive: false
        showFiles: !browser.folderMode
        nameFilters: browser.folderMode ? ["*"] : ["*.jpg", "*.jpeg", "*.png"]
    }
    Keys.onEscapePressed: back()
    Keys.onUpPressed: list.decrementCurrentIndex()
    Keys.onDownPressed: list.incrementCurrentIndex()
    Keys.onReturnPressed: openRow()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Backspace && files.parentFolder.toString()) {
            choose("", files.parentFolder, true);
            event.accepted = true;
        }
    }
    Heading {
        width: parent.width
        text: browser.folderMode ? Prefs.tr("Папка обоев", "Wallpaper folder") : Prefs.tr("Локальные обои", "Local wallpaper")
        hint: "PNG / JPEG  ·  32 MiB"
    }
    Action {
        id: up
        x: 0; y: 40; icon: "chevron"
        description: Prefs.tr("На уровень выше", "Parent folder")
        enabled: !!files.parentFolder.toString()
        onClicked: browser.choose("", files.parentFolder, true)
    }
    Meta {
        anchors { left: up.right; right: parent.right; verticalCenter: up.verticalCenter; leftMargin: 6 }
        text: browser.folderName
        elide: Text.ElideLeft
    }
    ListView {
        id: list
        anchors { top: up.bottom; left: parent.left; bottom: cancel.top; topMargin: 8; bottomMargin: 12 }
        width: Math.round(parent.width * 0.54)
        clip: true; spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: files
        delegate: Action {
            id: entry
            required property int index
            required property string fileName
            required property string filePath
            required property url fileUrl
            required property bool fileIsDir
            width: list.width; height: 34
            icon: fileIsDir ? "folder" : "image"
            label: fileName
            selected: list.currentIndex === index
            onClicked: {
                list.currentIndex = index;
                browser.choose(filePath, fileUrl, fileIsDir);
            }
        }
        Label {
            visible: !list.count
            width: parent.width
            text: browser.folderMode ? Prefs.tr("Нет вложенных папок", "No subfolders") : Prefs.tr("Нет подходящих файлов", "No matching files")
            color: Theme.muted; font.pixelSize: 12
        }
    }
    ScrollMark { anchors { left: list.right; top: list.top; bottom: list.bottom } view: list }
    Rectangle {
        anchors { left: list.right; right: parent.right; top: list.top; bottom: list.bottom; leftMargin: 14 }
        color: Theme.layer
        border.color: Theme.line
        Image {
            id: sample
            anchors.fill: parent
            anchors.margins: 5
            asynchronous: true
            autoTransform: true
            sourceSize: Qt.size(450, 450)
            source: browser.picture
            fillMode: Image.PreserveAspectFit
        }
        Label {
            visible: sample.status !== Image.Ready
            anchors.centerIn: parent
            width: parent.width - 24
            horizontalAlignment: Text.AlignHCenter
            text: browser.folderMode ? Prefs.tr("Добавить JPEG и PNG из открытой папки. Вложенные и скрытые файлы пропускаются. Фон останется прежним.",
                                                  "Add JPEG and PNG files from this folder. Skip hidden files and subfolders. Keep the current wallpaper.")
                 : sample.status === Image.Error ? Prefs.tr("Ошибка чтения", "Cannot read image")
                 : Prefs.tr("Выберите изображение", "Select an image")
            wrapMode: Text.WordWrap
            color: Theme.muted; font.pixelSize: 12
        }
    }
    Action {
        id: cancel
        anchors { left: parent.left; bottom: parent.bottom }
        height: 38
        label: Prefs.tr("Отмена", "Cancel")
        onClicked: browser.back()
    }
    Action {
        anchors { bottom: parent.bottom; right: parent.right }
        height: 38; ink: Theme.ivory; idle: Theme.shadow; icon: "check"
        label: browser.folderMode ? Prefs.tr("Добавить эту папку", "Add this folder") : Prefs.tr("Скопировать и применить", "Copy and apply")
        enabled: !Personal.busy && (browser.folderMode ? !!browser.folderName : sample.status === Image.Ready && !!browser.picked)
        onClicked: {
            if (browser.folderMode) Personal.request("folder", browser.folderName);
            else browser.chosen(browser.picked);
        }
    }
}
