pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 9
    property string output: ""
    property string picker: ""
    property var preview: null
    property bool local: false
    readonly property var names: Quickshell.screens.map(s => s.name).filter(n => !!n)
    readonly property var spec: Prefs.wallSpec(output)
    readonly property bool own: !!output && !!Prefs.desktop.wallScreens?.[output]
    readonly property bool custom: !!Prefs.wallUrl(spec.image)
    readonly property var works: [
        {id:"mist", title:Prefs.tr("Туман", "Mist")},
        {id:"city", title:Prefs.tr("Ночной город", "Nightfall")},
        {id:"ridge", title:Prefs.tr("Хребет", "Ridgeline")},
        {id:"grid", title:Prefs.tr("Сетка", "Grid")}
    ].concat(Prefs.vintage || spec.image === "higan" ? [{id:"higan", title:Prefs.tr("Хиган", "Higan")}] : [])
    readonly property var imports: [
        {id:"file", title:Prefs.tr("Добавить файл", "Add file")},
        {id:"folder", title:Prefs.tr("Добавить папку", "Add folder")}
    ]
    readonly property var items: local
        ? Personal.gallery.map((name, i) => ({id:name, title:Prefs.tr("Мои обои", "My wallpaper") + "  /  " + String(i + 1).padStart(2, "0")}))
        : works.concat(imports)
    function select(item) {
        if (!item) return;
        if (item.id === "file" || item.id === "folder") {
            picker = item.id;
            return;
        }
        if (item.id !== spec.image || (output && !own)) assignWall({image:item.id});
    }
    function inspect(item) {
        if (item && item.id !== "file" && item.id !== "folder")
            preview = Object.assign({}, spec, {image:item.id, title:item.title});
    }
    function assignWall(change) {
        Personal.request("wall", Object.assign({output:output}, spec, change));
    }
    function changeOutput(name) {
        preview = null;
        output = name;
        local = custom && Personal.gallery.length > 0;
        locate();
    }
    function locate() {
        const i = items.findIndex(item => item.id === spec.image);
        tiles.currentIndex = Math.max(0, i);
        tiles.positionViewAtIndex(tiles.currentIndex, GridView.Contain);
    }
    function endPicker() {
        picker = "";
        tiles.forceActiveFocus();
    }
    Component.onCompleted: {
        local = custom && Personal.gallery.length > 0;
        Personal.listWalls();
        Qt.callLater(locate);
    }
    onPreviewChanged: Ui.wallPreview = !!preview
    Component.onDestruction: if (preview) Ui.wallPreview = false
    onNamesChanged: if (output && !names.includes(output)) changeOutput("")
    onVisibleChanged: if (!visible) preview = null
    Connections {
        target: Personal
        function onGalleryChanged() {
            if (page.custom && Personal.gallery.includes(page.spec.image)) page.local = true;
            if (!Personal.gallery.length) page.local = false;
        }
        function onApplied(name) {
            if (name !== "wall" && name !== "folder") return;
            if (page.picker) page.endPicker();
            page.preview = null;
            page.local = name === "folder" ? Personal.gallery.length > 0 : page.custom;
            Qt.callLater(page.locate);
        }
    }
    Connections {
        target: Ui
        function onViewChanged() { if (Ui.view !== "settings") page.preview = null; }
    }
    Column {
        visible: !page.picker
        width: page.width; spacing: 9
        Heading {
            width: parent.width
            text: Prefs.tr("Обои", "Wallpaper")
            hint: page.own ? Prefs.tr("СВОИ НАСТРОЙКИ", "CUSTOM") : "BLACK ARCHIVE"
        }
        Choice {
            dense: true
            values: [""].concat(page.names)
            labels: [Prefs.tr("Общие", "Shared")].concat(page.names)
            current: page.output
            onPicked: name => page.changeOutput(name)
        }
        Row {
            width: parent.width; spacing: 6
            visible: Personal.gallery.length > 0 || !!page.output
            Action {
                label: "KUON"; height: 32; idle: Theme.raised
                selected: !page.local
                onClicked: { page.local = false; Qt.callLater(page.locate); }
            }
            Action {
                visible: Personal.gallery.length > 0
                label: Prefs.tr("Мои", "Local") + "   ·   " + Personal.gallery.length
                selected: page.local; height: 32; idle: Theme.raised
                onClicked: { page.local = true; Qt.callLater(page.locate); }
            }
            Action {
                visible: page.local
                icon: "folder"; height: 32
                label: Prefs.tr("Импорт", "Import")
                description: Prefs.tr("К выбору файла или папки", "Browse files or folders")
                onClicked: page.picker = "file"
            }
            Action {
                visible: page.own
                icon: "undo"; height: 32
                enabled: !Personal.busy
                label: Prefs.tr("Как у всех", "Use shared")
                onClicked: Personal.request("wall", {output:page.output, inherit:true})
            }
        }
        Item {
            width: parent.width; height: page.items.length <= 3 ? 123 : 246
            GridView {
                id: tiles
                width: parent.width; height: parent.height
                clip: true
                cellWidth: Math.floor(width / 3)
                cellHeight: 123
                model: page.items
                reuseItems: true
                cacheBuffer: 0
                boundsBehavior: Flickable.StopAtBounds
                activeFocusOnTab: true
                keyNavigationEnabled: true
                highlightMoveDuration: Prefs.fast
                Keys.onReturnPressed: page.select(page.items[currentIndex])
                Keys.onEnterPressed: page.select(page.items[currentIndex])
                Keys.onSpacePressed: page.inspect(page.items[currentIndex])
                delegate: Hit {
                    id: tile
                    required property int index
                    required property var modelData
                    readonly property bool add: modelData.id === "file" || modelData.id === "folder"
                    width: tiles.cellWidth - 5; height: tiles.cellHeight - 6
                    activeFocusOnTab: false
                    idle: Theme.layer
                    selected: page.spec.image === modelData.id
                    description: modelData.title
                    Keys.onSpacePressed: page.inspect(modelData)
                    border.color: selected || activeFocus ? Theme.rose : Theme.edge
                    onClicked: {
                        tiles.currentIndex = index;
                        tiles.forceActiveFocus();
                        page.select(modelData);
                    }
                    Loader {
                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 4 }
                        height: parent.height - 34
                        active: !tile.add && tile.visible
                        sourceComponent: Wallpaper {
                            choice: tile.modelData.id
                            small: true; dim: page.spec.dim; fit: page.spec.fit
                        }
                    }
                    Icon {
                        visible: tile.add
                        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: -10 }
                        name: tile.modelData.id === "folder" ? "folder" : "image"
                        ink: Theme.rose; size: 26
                    }
                    Label {
                        anchors { left: parent.left; right: parent.right; rightMargin: tile.selected ? 26 : 8; leftMargin: 10; bottom: parent.bottom; bottomMargin: 7 }
                        font.pixelSize: 12
                        text: tile.description
                        color: tile.selected ? Theme.rose : Theme.text
                    }
                    Icon {
                        visible: tile.selected
                        name: "check"; size: 15; ink: Theme.rose
                        anchors { right: parent.right; rightMargin: 9; bottom: parent.bottom; bottomMargin: 7 }
                    }
                    Action {
                        visible: !tile.add
                        anchors { right: parent.right; top: parent.top; margins: 7 }
                        width: 29; height: 27; icon: "expand"; iconSize: 16
                        activeFocusOnTab: false
                        description: Prefs.tr("На весь экран", "Full screen")
                        idle: Theme.fade(Theme.bg, .82)
                        onClicked: { tiles.currentIndex = tile.index; page.inspect(tile.modelData); }
                    }
                }
            }
            ScrollMark { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } view: tiles }
        }
        Choice {
            title: Prefs.tr("Масштабирование", "Scaling")
            values: ["cover", "contain", "stretch"]
            labels: Prefs.ru ? ["Заполнить", "Вместить", "Растянуть"] : ["Fill", "Fit", "Stretch"]
            current: page.spec.fit
            enabled: !["grid", "higan"].includes(page.spec.image)
            onPicked: value => page.assignWall({fit:value})
        }
        RangeBar {
            id: shade
            width: parent.width; height: 55
            label: Prefs.tr("Затемнение обоев", "Wallpaper dimming")
            from: 0; to: 65; step: 5
            property int draft: -1
            value: draft < 0 ? page.spec.dim : draft
            displayValue: value + "%"
            onMoved: n => {
                draft = n;
                if (!sliding) save();
            }
            function save() {
                if (draft >= 0 && draft !== page.spec.dim) page.assignWall({dim:draft});
                draft = -1;
            }
            onSlidingChanged: if (!sliding) save()
        }
    }
    Loader {
        width: page.width
        active: !!page.picker
        visible: active
        focus: active
        sourceComponent: WallpaperBrowser {
            folderMode: page.picker === "folder"
            onBack: page.endPicker()
            onChosen: path => Personal.request("wall", {output:page.output, source:path, fit:page.spec.fit, dim:page.spec.dim})
        }
    }
    LazyLoader {
        active: !!page.preview
        component: WallPreview {
            screenName: page.output || Ui.output
            item: page.preview
            onDismissed: { page.preview = null; tiles.forceActiveFocus(); }
            onChosen: (image, fit, dim) => page.assignWall({image, fit, dim})
        }
    }
}
