pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Item {
    id: panel
    implicitHeight: 382
    Component.onCompleted: { reset(); Personal.listThemes(); }
    property string theme: ""
    property int size: 24
    readonly property var saved: Prefs.personal.cursor
    function reset() {
        theme = Personal.themes.includes(saved?.theme) ? saved.theme : (Personal.themes[0] || "");
        size = saved?.size ?? 24;
        if (theme) Personal.preview(theme, size);
    }
    onVisibleChanged: if (visible) { reset(); Personal.listThemes(); }
    onSavedChanged: if (visible) reset()
    Connections {
        target: Personal
        function onThemesChanged() { if (panel.visible) panel.reset(); }
    }
    Heading {
        width: parent.width
        text: Prefs.tr("Курсор", "Cursor")
        hint: "Xcursor"
    }
    Rectangle {
        id: sample
        anchors { top: parent.top; topMargin: 46; right: parent.right }
        width: 132; height: Math.min(132, panel.height - 201)
        clip: true
        color: Theme.layer; radius: 3; topRightRadius: 12
        border.color: Theme.line
        GridLines { anchors.fill: parent; pitch: 14 }
        Image {
            anchors.centerIn: parent
            source: Personal.icon
            fillMode: Image.PreserveAspectFit
            width: panel.size; height: panel.size
        }
        Meta { visible: !Personal.icon; anchors.centerIn: parent; text: "—" }
    }
    ListView {
        id: themes
        anchors { top: sample.top; bottom: sample.bottom; left: parent.left; right: sample.left; rightMargin: 16 }
        clip: true; spacing: 3
        boundsBehavior: Flickable.StopAtBounds
        model: Personal.themes
        currentIndex: Personal.themes.indexOf(panel.theme)
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Action {
            required property string modelData
            width: themes.width; height: 36
            selected: panel.theme === modelData
            icon: selected ? "check" : "pointer"
            label: modelData
            onClicked: { panel.theme = modelData; Personal.preview(panel.theme, panel.size); }
        }
        Label {
            anchors.fill: parent
            visible: !themes.count
            text: Prefs.tr("Установленные темы не найдены.", "No installed cursor themes found.")
            wrapMode: Text.WordWrap; font.pixelSize: 12; color: Theme.muted
        }
    }
    ScrollMark { anchors { left: themes.right; top: themes.top; bottom: themes.bottom } view: themes }
    RangeBar {
        id: slider
        anchors { left: parent.left; right: parent.right; top: sample.bottom; topMargin: 12 }
        label: Prefs.tr("Размер", "Size")
        displayValue: panel.size + " px"
        enabled: !!panel.theme
        from: 0; to: Personal.sizes.length - 1
        value: Math.max(0, Personal.sizes.indexOf(panel.size))
        onMoved: index => {
            panel.size = Personal.sizes[index];
            Personal.preview(panel.theme, panel.size);
        }
    }
    Label {
        anchors { left: parent.left; right: parent.right; top: slider.bottom }
        wrapMode: Text.WordWrap
        font.pixelSize: 12; color: Theme.muted
        text: Prefs.tr("Для уже запущенных приложений и оболочки может потребоваться повторный вход в KUON.",
                       "Running applications and the shell may need a new KUON login to pick up the cursor.")
    }
    ApplyBar {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        changed: !!Personal.icon && !!panel.theme && (panel.theme !== panel.saved?.theme || panel.size !== panel.saved?.size)
        canReset: !!panel.saved
        onApply: Personal.request("cursor", {theme:panel.theme, size:panel.size})
        onReset: Personal.request("cursor", null)
    }
}
