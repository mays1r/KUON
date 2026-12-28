pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

Card {
    id: root
    required property bool navigating
    readonly property bool compact: height < 345
    readonly property int count: Apps.all.length + Apps.favorites.length
    property int selection: 0

    accent: "#85546d"

    function move(direction) {
        if (!count) return;
        selection = (selection + count + direction) % count;
        if (selection < Apps.favorites.length)
            favorites.positionViewAtIndex(selection, ListView.Contain);
        else
            apps.positionViewAtIndex(selection - Apps.favorites.length, ListView.Contain);
    }
    function launch() {
        Apps.launch(selection < Apps.favorites.length ? Apps.favorites[selection]
                                                      : Apps.all[selection - Apps.favorites.length]);
    }
    function reset() {
        selection = 0;
        apps.positionViewAtBeginning();
        favorites.positionViewAtBeginning();
    }
    onCountChanged: if (selection >= count) selection = 0

    Heading {
        id: pinned
        x: 12; y: 12; width: parent.width - 24
        text: Prefs.tr("Избранное", "Favorites")
        hint: Apps.favorites.length + " / 8"
        visible: Apps.favorites.length > 0
    }

    ListView {
        id: favorites
        anchors { left: pinned.left; top: pinned.bottom; topMargin: 8; right: pinned.right }
        height: root.compact ? 54 : 68
        orientation: ListView.Horizontal
        visible: pinned.visible
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: Apps.favorites
        spacing: 6
        currentIndex: root.selection < count ? root.selection : -1
        highlightMoveDuration: 0
        delegate: Hit {
            id: favorite
            required property int index
            required property var modelData
            width: Math.floor((favorites.width - 18) / 4)
            height: favorites.height
            description: modelData.name
            selected: root.navigating && root.selection === index
            idle: "#131115"
            border.color: selected ? Theme.dim : hovered ? Theme.tint : Theme.edge
            onClicked: Apps.launch(modelData)
            AppIcon {
                anchors { top: parent.top; topMargin: root.compact ? 6 : 10; horizontalCenter: parent.horizontalCenter }
                size: root.compact ? 22 : 26
                icon: favorite.modelData.icon
            }
            Label {
                anchors { bottom: parent.bottom; bottomMargin: root.compact ? 5 : 8; horizontalCenter: parent.horizontalCenter }
                width: parent.width - 10
                horizontalAlignment: Text.AlignHCenter
                text: favorite.modelData.name
                font.pixelSize: 12
                color: favorite.selected ? Theme.glow : Theme.text
            }
        }
    }
    Heading {
        id: library
        y: pinned.visible ? favorites.y + favorites.height + 12 : 12
        x: 12; width: parent.width - 24
        text: Prefs.tr("Приложения", "Applications")
        hint: String(Apps.all.length).padStart(2, "0")
    }
    ListView {
        id: apps
        anchors { left: library.left; right: library.right; rightMargin: 6; top: library.bottom; topMargin: 6; bottom: parent.bottom; bottomMargin: 10 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: Apps.all
        currentIndex: root.selection - Apps.favorites.length
        highlightMoveDuration: 0
        delegate: ApplicationRow {
            required property int index
            required property var modelData
            width: apps.width
            height: Math.floor(apps.height / Math.max(1, Math.round(apps.height / (root.compact ? 34 : 40))))
            app: modelData
            showPin: true
            selected: root.navigating && apps.currentIndex === index
            onClicked: Apps.launch(modelData)
        }
    }
    ScrollMark {
        anchors { right: library.right; top: apps.top; bottom: apps.bottom }
        view: apps
    }
    Label {
        anchors.centerIn: apps
        visible: Apps.all.length === 0
        text: Apps.loaded ? Prefs.tr("Приложения не найдены", "No applications found")
                          : Prefs.tr("Чтение каталога…", "Reading catalog…")
        color: Theme.muted
    }
}
