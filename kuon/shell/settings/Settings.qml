pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"
import "Pages.js" as Pages

Frame {
    id: settings
    property bool closing: false
    readonly property var groups: Pages.catalog(Prefs.ru)
    readonly property var current: {
        for (const g of groups) {
            for (const p of g.tabs) if (p.id === Ui.route) return p;
        }
        return groups[0].tabs[0];
    }
    readonly property var group: groups[current.category]
    readonly property int tab: group.tabs.findIndex(p => p.id === current.id)
    readonly property bool home: current.id === "home"
    readonly property bool compact: height < 580
    readonly property bool wide: !home && width >= (current.id === "plugins" ? 1120 : 1010)
    readonly property bool live: visible && Ui.view === "settings"
    readonly property int gutter: compact ? 14 : 22
    readonly property bool searching: !!find.text.trim()
    readonly property var matches: searching ? Pages.match(groups, find.text) : []
    property int resultIndex: 0
    property bool loadedUpdates: false

    function reset() {
        find.text = "";
        if (current.id === "updates") loadedUpdates = true;
        scroll.contentY = 0;
        find.begin();
    }
    function select(page) {
        find.text = "";
        Ui.route = page.id;
        if (page.id === "updates") loadedUpdates = true;
        scroll.contentY = 0;
        Personal.message = "";
    }
    function switchTab(delta) {
        if (home) { category(delta); return; }
        const n = group.tabs.length;
        select(group.tabs[(tab + n + delta) % n]);
        tabs.itemAt(tab)?.forceActiveFocus();
    }
    function category(index) {
        const i = (index + groups.length) % groups.length;
        select(groups[i].tabs[0]);
        navigation.itemAt(i)?.forceActiveFocus();
    }
    function chooseResult(index) {
        if (matches[index]) {
            select(matches[index]);
            if (home) navigation.itemAt(0)?.forceActiveFocus();
            else tabs.itemAt(tab)?.forceActiveFocus();
        }
    }
    function back() {
        if (searching) {
            find.text = "";
            find.begin();
        } else Ui.close();
    }

    Connections {
        target: Ui
        function onCycleTabs(delta) { if (settings.live && !Displays.pending) settings.switchTab(delta); }
    }
    Keys.onEscapePressed: back()
    Keys.onPressed: event => {
        if (event.modifiers & Qt.ControlModifier) {
            const delta = Ui.tabDelta(event);
            if (delta) {
                switchTab(delta);
                event.accepted = true;
            } else if (event.key === Qt.Key_F) {
                find.begin();
                find.input.selectAll();
                event.accepted = true;
            }
        } else if (!searching && (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)) {
            const delta = event.key === Qt.Key_PageDown ? 1 : -1;
            scroll.contentY = Math.max(0, Math.min(scroll.contentHeight - scroll.height, scroll.contentY + 0.8 * delta * scroll.height));
            event.accepted = true;
        } else if (event.key === Qt.Key_F1) {
            Ui.toggle("keys", Ui.output);
            event.accepted = true;
        }
    }

    Rectangle {
        id: sidebar
        x: 1; y: 3; height: parent.height - 4
        width: settings.compact ? 212 : 230
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.selected }
            GradientStop { position: 0.23; color: Theme.card }
            GradientStop { position: 1; color: Theme.layer }
        }
        GridLines { width: parent.width; height: find.y; pitch: 27 }
        Rectangle { anchors.right: parent.right; height: parent.height; width: 1; color: Theme.line }
        Image {
            id: mark
            x: 17; y: settings.compact ? 11 : 21
            source: "../assets/mark.svg"
            width: settings.compact ? 26 : 34; height: width
            sourceSize: Qt.size(width * 2, width * 2)
        }
        Label {
            anchors { left: mark.right; leftMargin: 11; verticalCenter: mark.verticalCenter }
            text: Prefs.tr("Настройки", "Settings")
            color: Theme.ivory; font.pixelSize: settings.compact ? 18 : 21; font.weight: Font.Bold
        }
        Field {
            id: find
            anchors { top: mark.bottom; topMargin: settings.compact ? 9 : 20; horizontalCenter: parent.horizontalCenter }
            width: parent.width - 24; height: settings.compact ? 35 : 40
            hint: Prefs.tr("Найти параметр", "Find a setting")
            onTextChanged: { settings.resultIndex = 0; nav.contentY = 0; }
            onDismissed: settings.back()
            onAccept: settings.searching ? settings.chooseResult(settings.resultIndex)
                                          : settings.category(settings.current.category)
            onMove: delta => {
                if (!settings.searching) {
                    settings.category(settings.current.category + (delta < 0 ? -1 : 0));
                    return;
                }
                const n = settings.matches.length;
                if (n) {
                    settings.resultIndex = (settings.resultIndex + delta + n) % n;
                    nav.reveal(results.itemAt(settings.resultIndex));
                }
            }
        }
        PageScroll {
            id: nav
            anchors { left: parent.left; right: parent.right; top: find.bottom; topMargin: settings.compact ? 8 : 18; bottom: stamp.top; bottomMargin: 5 }
            contentHeight: menu.height
            readonly property int rowSize: Math.max(settings.compact ? 23 : 28, Math.min(settings.compact ? 34 : 42,
                Math.floor((height + menu.spacing) / settings.groups.length) - menu.spacing))
            Rectangle {
                visible: !settings.searching
                x: 10; width: menu.width; height: nav.rowSize
                y: settings.current.category * (nav.rowSize + menu.spacing)
                color: Theme.selected; radius: 3; topRightRadius: 10
                border.color: Theme.line
                Behavior on y {
                    enabled: settings.live && Prefs.motion
                    NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic }
                }
                Rectangle { x: 0; y: 4; width: 3; height: parent.height - 8; color: Theme.rose }
            }
            Column {
                id: menu
                x: 10; width: parent.width - 20
                spacing: settings.compact ? 1 : 4
                Repeater {
                    id: navigation
                    model: settings.groups.length
                    Action {
                        required property int index
                        visible: !settings.searching
                        selected: settings.current.category === index
                        width: parent.width
                        height: nav.rowSize
                        color: pressed ? Theme.shadow : hovered && !selected ? Theme.hover : "transparent"
                        ink: selected ? Theme.rose : hovered ? Theme.ivory : Theme.text
                        icon: settings.groups[index].icon
                        label: settings.groups[index].title
                        inset: selected ? 14 : 10; iconSize: 17
                        Behavior on inset { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                        onClicked: settings.category(index)
                        Keys.onUpPressed: settings.category(index - 1)
                        Keys.onDownPressed: settings.category(index + 1)
                        Keys.onRightPressed: settings.switchTab(1)
                        Keys.onLeftPressed: settings.switchTab(-1)
                    }
                }
                Repeater {
                    id: results
                    model: settings.matches
                    Hit {
                        id: result
                        required property var modelData
                        required property int index
                        width: menu.width; height: 55
                        selected: settings.resultIndex === index
                        description: modelData.title
                        onClicked: settings.chooseResult(index)
                        Label {
                            x: 9; y: 8; width: parent.width - 18
                            text: result.modelData.title
                            color: result.selected ? Theme.rose : Theme.text
                            font.pixelSize: 13; font.weight: Font.Medium
                        }
                        Label {
                            x: 9; y: 29; width: parent.width - 18
                            text: settings.groups[result.modelData.category].title
                            color: Theme.muted; font.pixelSize: 11
                        }
                    }
                }
                Note {
                    visible: settings.searching && !settings.matches.length
                    text: Prefs.tr("Ничего не найдено", "No matching settings")
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
        ScrollMark { anchors { right: parent.right; top: nav.top; bottom: nav.bottom } view: nav }
        Item {
            id: stamp
            anchors.bottom: parent.bottom
            width: parent.width; height: settings.compact ? 0 : 54; visible: height > 0
            Rectangle { x: 18; width: parent.width - 36; height: 1; color: Theme.edge }
            Meta {
                x: 19; anchors.verticalCenter: parent.verticalCenter
                color: Theme.rose
                text: "KUON  /  " + Prefs.version
                font.letterSpacing: 1
            }
            Action {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                icon: "keyboard"; description: Prefs.tr("Сочетания клавиш", "Keyboard shortcuts")
                onClicked: Ui.toggle("keys", Ui.output)
            }
        }
    }

    Item {
        id: head
        anchors { left: sidebar.right; leftMargin: settings.gutter; right: parent.right; rightMargin: settings.gutter }
        y: settings.compact ? 9 : 19
        height: settings.compact ? 35 : 42
        Meta {
            id: number
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.rose; font.pixelSize: 13; font.letterSpacing: 1
            text: String(settings.current.category).padStart(2, "0") + "  /"
        }
        Label {
            anchors { left: number.right; leftMargin: 14; verticalCenter: parent.verticalCenter; right: sessionMark.left; rightMargin: 12 }
            text: settings.home ? Prefs.tr("Мой рабочий стол", "My desktop") : settings.group.title
            color: Theme.ivory; font.pixelSize: settings.compact ? 22 : 27; font.weight: Font.Bold
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: 15
        }
        Meta {
            id: sessionMark
            anchors { right: dismiss.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
            color: Theme.muted; font.pixelSize: 11
            text: Prefs.preview ? Prefs.tr("ПРЕДПРОСМОТР", "PREVIEW") : "BLACK ARCHIVE"
            font.letterSpacing: 1.6
            visible: head.width > 510
        }
        Action {
            id: dismiss
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            icon: "close"; description: Prefs.tr("Закрыть", "Close")
            onClicked: Ui.close()
        }
    }
    Flow {
        id: sections
        visible: !settings.home
        anchors { top: head.bottom; topMargin: settings.compact ? 6 : 13; left: head.left; right: head.right }
        spacing: 5
        Repeater {
            id: tabs
            model: settings.group.tabs.length
            Action {
                id: chip
                required property int index
                label: settings.group.tabs[index]?.title || ""
                selected: settings.tab === index
                height: settings.compact ? 33 : 37
                inset: settings.compact ? 10 : 15
                onClicked: { settings.select(settings.group.tabs[index]); forceActiveFocus(); }
                Keys.onLeftPressed: settings.switchTab(-1)
                Keys.onRightPressed: settings.switchTab(1)
                Rectangle {
                    width: chip.selected ? parent.width - 12 : 0; height: 2
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                    color: Theme.rose
                    Behavior on width { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
    Rectangle {
        id: line
        anchors { left: head.left; right: head.right; top: settings.home ? head.bottom : sections.bottom; topMargin: 7 }
        color: Theme.edge; height: 1
    }
    PageScroll {
        id: scroll
        anchors { left: head.left; right: head.right; top: line.bottom; topMargin: settings.compact ? 10 : 18; bottom: foot.top; bottomMargin: 4 }
        contentHeight: (settings.home ? editor.height : Math.max(editor.height, tips.y + tips.height)) + 6
        Card {
            id: editor
            x: 0; width: scroll.width - (settings.wide ? 238 : 9)
            height: Math.max(72, (updatePage.visible ? updatePage.height : pane.height) + 2 * padding)
            readonly property int padding: settings.home ? 1 : settings.compact ? 13 : 18
            color: settings.home ? "transparent" : Theme.fade(Theme.card, Theme.sheetAlpha)
            border.width: settings.home ? 0 : Theme.stroke
            Loader {
                id: pane
                x: editor.padding; y: x
                width: parent.width - x * 2
                // Reuse Home across consecutive visits on this output. Any
                // other page still unloads after the closing animation.
                property bool warmHome: false
                visible: settings.live || settings.closing
                active: (visible || (warmHome && settings.home)) && settings.current.id !== "updates"
                onVisibleChanged: {
                    if (!visible) reveal.stop();
                    else if (warmHome && settings.home) reveal.restart();
                }
                property real entry: 1
                opacity: 0.5 + 0.5 * entry
                transform: Translate { y: (1 - pane.entry) * 12 }
                source: active ? settings.current.file + ".qml" : ""
                focus: active
                onLoaded: {
                    const homePage = item as Home;
                    warmHome = !!homePage;
                    if (homePage) homePage.viewportHeight = Qt.binding(() => scroll.height);
                    reveal.restart();
                }
                NumberAnimation {
                    id: reveal
                    target: pane; property: "entry"
                    from: 0; to: 1
                    duration: Prefs.duration
                    easing.type: Easing.OutCubic
                }
            }
            // An in-flight update must survive navigation and closing the sheet.
            Loader {
                id: updatePage
                x: editor.padding; y: x
                width: parent.width - x * 2
                active: settings.loadedUpdates
                visible: (settings.live || settings.closing) && settings.current.id === "updates"
                source: "Updates.qml"
            }
        }
        Card {
            id: tips
            visible: !settings.home
            x: settings.wide ? editor.width + 16 : 0
            y: settings.wide ? 0 : editor.height + 12
            width: settings.wide ? scroll.width - x - 10 : editor.width
            height: notes.height + 32
            accent: Theme.dim
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.raised }
                GradientStop { position: 1; color: Theme.card }
            }
            GridLines { anchors.fill: parent; pitch: 29 }
            Column {
                id: notes
                x: 16; y: 16; width: parent.width - 32; spacing: 13
                Meta {
                    text: Prefs.tr("ПОДСКАЗКА", "GUIDE")
                    font.pixelSize: 11; font.letterSpacing: 1.8; color: Theme.rose
                }
                Note { text: settings.current.hint; lineHeight: 1.22; color: Theme.text }
                Rectangle { height: 1; width: parent.width; color: Theme.line }
                Note {
                    text: Prefs.tr("Ctrl + Q / E   ·   вкладки\nTab   ·   следующий элемент\nEsc   ·   назад или закрыть",
                                   "Ctrl + Q / E   ·   tabs\nTab   ·   next control\nEsc   ·   back or close")
                    font.pixelSize: 12; lineHeight: 1.36
                }
            }
        }
    }
    ScrollMark { anchors { right: scroll.right; top: scroll.top; bottom: scroll.bottom } view: scroll }
    Item {
        id: foot
        anchors { left: head.left; right: head.right; bottom: parent.bottom }
        height: Math.max(settings.compact ? 28 : 43, note.implicitHeight + 10)
        Rectangle { height: 1; width: parent.width; color: Theme.edge }
        Note {
            id: note
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 12
            text: Prefs.error ? Prefs.tr("Ошибка записи профиля", "Could not write profile")
                : Personal.message || (Prefs.preview ? Prefs.tr("Временный профиль · Изменения не затрагивают основную систему", "Preview profile · Host settings stay unchanged")
                                                     : Prefs.tr("Личный профиль KUON", "Personal KUON profile"))
            color: Prefs.error || Personal.message ? Theme.rose : Theme.muted
        }
    }
    ConfirmDisplay { anchors.fill: parent }
}
