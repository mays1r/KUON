pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Item {
    id: page
    readonly property int galleryHeight: 410
    implicitHeight: importing ? galleryHeight : galleryHeight + 68
    property bool importing: false
    readonly property real tileHeight: Math.floor((galleryHeight - 142) / 2)
    readonly property var gallery: [
        {id:"mist", title:Prefs.tr("Туман", "Mist")},
        {id:"city", title:Prefs.tr("Ночной город", "Nightfall")},
        {id:"ridge", title:Prefs.tr("Хребет", "Ridgeline")}
    ]
    readonly property var other: [{id:"grid", title:Prefs.tr("Сетка", "Grid")}]
        .concat(Prefs.vintage ? [{id:"higan", title:Prefs.tr("Хиган", "Higan")}] : [])
        .concat(Prefs.customImage ? [{id:"custom", title:Prefs.tr("Свои", "Local")}] : [])
        .concat([{id:"add", title:Prefs.tr("Импорт", "Import")}])
    onVisibleChanged: if (!visible) importing = false
    Connections {
        target: Personal
        function onApplied(name) {
            if (name === "import") {
                page.importing = false;
                page.forceActiveFocus();
            }
        }
    }
    component Tile: Hit {
        id: tile
        required property var modelData
        readonly property bool add: modelData.id === "add"
        height: page.tileHeight
        idle: Theme.layer
        selected: !add && Prefs.wallpaper === modelData.id
        description: modelData.title
        border.color: selected || activeFocus ? Theme.rose : Theme.edge
        onClicked: {
            if (add) page.importing = true;
            else if (!selected) Personal.request("wallpaper", modelData.id);
        }
        Loader {
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 4 }
            height: parent.height - 36
            active: tile.visible && !tile.add
            sourceComponent: Wallpaper { choice: tile.modelData.id; small: true }
        }
        Icon {
            visible: tile.add
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: -12 }
            name: "folder"; ink: Theme.rose; size: 24
        }
        Label {
            anchors { left: parent.left; right: parent.right; rightMargin: tile.selected ? 30 : 8; leftMargin: 10; bottom: parent.bottom; bottomMargin: 8 }
            font.pixelSize: 12
            text: tile.description
            color: tile.selected ? Theme.rose : Theme.text
        }
        Icon {
            visible: tile.selected
            name: "check"; size: 15; ink: Theme.rose
            anchors { right: parent.right; rightMargin: 9; bottom: parent.bottom; bottomMargin: 8 }
        }
    }

    Item {
        width: parent.width; height: page.galleryHeight
        visible: !page.importing
        Heading {
            width: parent.width
            text: Prefs.tr("Обои", "Wallpaper")
            hint: "BLACK ARCHIVE"
        }
        Row {
            y: 44; spacing: 8
            Repeater {
                model: page.gallery
                Tile { width: Math.floor((page.width - 16) / 3) }
            }
        }
        Row {
            y: 52 + page.tileHeight; spacing: 8
            Repeater {
                model: page.other
                Tile { width: Math.floor((page.width + 8) / page.other.length) - 8 }
            }
        }
        Choice {
            anchors.bottom: parent.bottom
            title: Prefs.tr("Масштабирование", "Scaling")
            option: "fit"
            values: ["cover", "contain", "stretch"]
            labels: Prefs.ru ? ["Заполнить", "Вместить", "Растянуть"] : ["Fill", "Fit", "Stretch"]
        }
    }
    OptionRange {
        visible: !page.importing
        y: page.galleryHeight + 11
        option: "wallpaperDim"; label: Prefs.tr("Затемнение обоев", "Wallpaper dimming")
        from: 0; to: 65; step: 5; suffix: "%"
    }
    Loader {
        anchors.fill: parent
        active: page.importing
        focus: active
        sourceComponent: WallpaperBrowser {
            focus: true
            onVisibleChanged: if (visible) forceActiveFocus()
            onBack: {
                page.importing = false;
                page.forceActiveFocus();
            }
        }
    }
}
