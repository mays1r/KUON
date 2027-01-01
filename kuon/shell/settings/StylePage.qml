pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 12
    readonly property var catalog: Prefs.desktop.style
    readonly property var saved: catalog?.presets || []
    readonly property var design: Prefs.appearance
    readonly property var names: ["BLACK ARCHIVE", "SILVER TYPE", "DARK CLARET", "POLAR GRAPHITE"]
    readonly property bool dense: width < 532
    property int section: 0
    property bool applying: false
    property int revision: 0
    readonly property bool changed: !!Prefs.themePreview && !!catalog &&
        Object.keys(design).some(k => design[k] !== catalog.current[k])

    function preview(item) {
        if (!item) return;
        Prefs.themePreview = Object.assign({}, item);
        ++revision;
    }
    function edit(key, value) {
        if (design[key] === value) return;
        Prefs.themePreview = Object.assign({}, design, {[key]:value});
    }
    function cancel() {
        Prefs.themePreview = null;
        ++revision;
    }
    function apply() {
        if (!changed || Personal.busy) return;
        applying = true;
        Personal.request("style", { action:"apply", style:design });
    }
    Connections {
        target: Personal
        function onApplied(key) {
            if (key === "style" && page.applying) {
                page.applying = false;
                page.cancel();
            }
        }
        function onFailedChanged() { if (Personal.failed) page.applying = false; }
    }
    Connections {
        target: Ui
        function onViewChanged() { if (Ui.view !== "settings") page.cancel(); }
    }
    Component.onDestruction: if (Prefs.themePreview) Prefs.themePreview = null
    Keys.onPressed: event => {
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Return) {
            apply();
            event.accepted = true;
        }
    }

    Heading {
        width: parent.width
        text: Prefs.tr("Темы", "Themes")
        hint: page.changed ? Prefs.tr("ПРЕДПРОСМОТР", "LIVE PREVIEW") : Theme.paletteName
    }
    Row {
        spacing: 7
        Repeater {
            model: page.catalog?.builtins || []
            Hit {
                id: tile
                required property var modelData
                required property int index
                readonly property var look: modelData
                readonly property bool current: page.design.palette === look.palette
                width: Math.floor((page.width - 21) / 4)
                height: page.dense ? 76 : 90
                description: page.names[index]
                idle: Theme.layer
                border.color: activeFocus || current ? Theme.rose : Theme.line
                border.width: activeFocus ? 2 : 1
                onClicked: page.preview(look)
                Rectangle {
                    x: 5; y: 5; width: parent.width - 10; height: parent.height - 33
                    topRightRadius: tile.look.rounding
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: tile.look.canvas }
                        GradientStop { position: 1; color: Theme.blend(tile.look.canvas, tile.look.accent, .16) }
                    }
                    Rectangle {
                        x: 0; y: 0; width: 2; height: parent.height
                        color: tile.look.accent
                    }
                    Label {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        color: tile.look.ink; text: "Aa"; font.pixelSize: page.dense ? 21 : 27; font.weight: Font.DemiBold
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 8 }
                        spacing: 3
                        Repeater {
                            model: [tile.look.ink, tile.look.accent, Theme.blend(tile.look.canvas, tile.look.accent, .46)]
                            Rectangle {
                                required property var modelData
                                width: page.dense ? 8 : 11; height: width; radius: Math.min(4, tile.look.rounding / 3)
                                color: modelData
                            }
                        }
                    }
                }
                Meta {
                    x: 5; width: parent.width - 10; height: 27; y: parent.height - 27
                    text: tile.description
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: page.dense ? 10 : 11; minimumPixelSize: 8; fontSizeMode: Text.HorizontalFit
                    font.weight: Font.DemiBold; color: tile.current ? Theme.rose : Theme.text
                }
            }
        }
    }
    Row {
        width: parent.width; spacing: 7
        Action {
            width: Math.floor((page.width - 14) * .38); height: 37
            icon: "reboot"; label: Prefs.tr("По умолчанию", "Defaults")
            onClicked: page.preview(page.catalog.builtins[0])
        }
        Action {
            width: Math.floor((page.width - 14) * .27); height: 37
            label: Prefs.tr("Отмена", "Cancel")
            enabled: page.changed && !page.applying
            onClicked: page.cancel()
        }
        Action {
            width: Math.floor((page.width - 14) * .35); height: 37
            icon: "check"; idle: Theme.shadow; ink: Theme.ivory
            label: Prefs.tr("Применить", "Apply")
            enabled: page.changed && !Personal.busy
            onClicked: page.apply()
        }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.line }
    Choice {
        values: [0, 1, 2, 3]
        labels: Prefs.ru ? ["Цвет", "Форма", "Панель и Нимб", "Мои темы"] : ["Colour", "Shape", "Panel & Nimb", "My themes"]
        dense: true
        current: page.section
        onPicked: n => page.section = n
    }
    Loader {
        width: parent.width
        enabled: !page.applying
        sourceComponent: [colors, shape, island, library][page.section]
    }
    Component {
        id: colors
        ThemeColors {
            design: page.design; revision: page.revision
            onEdited: (key, value) => page.edit(key, value)
        }
    }
    component Slider: RangeBar {
        required property string key
        property string suffix: " px"
        height: 54
        width: parent.width
        value: page.design[key] ?? from
        displayValue: value + suffix
        onMoved: n => page.edit(key, n)
    }
    Component {
        id: shape
        Column {
            spacing: 6
            Slider { key: "opacity"; from: 75; to: 100; suffix: "%"; label: Prefs.tr("Непрозрачность окон KUON", "KUON surface opacity") }
            Slider { key: "stroke"; from: 0; to: 3; label: Prefs.tr("Толщина границ", "Border weight") }
            Slider { key: "rounding"; from: 0; to: 20; label: Prefs.tr("Скругление углов", "Corner radius") }
            Choice {
                title: Prefs.tr("Скорость переходов", "Transition speed")
                values: [75, 100, 125, 150]; labels: values.map(v => v + "%")
                current: page.design.speed; enabled: Prefs.motion
                onPicked: n => page.edit("speed", n)
            }
            Note {
                visible: !Prefs.motion
                text: Prefs.tr("Анимации отключены в настройках доступности.", "Motion is disabled in Accessibility.")
            }
        }
    }
    Component {
        id: island
        Column {
            spacing: 5
            Slider { key: "height"; from: 36; to: 60; label: Prefs.tr("Высота панели", "Panel height") }
            Slider { key: "barOpacity"; from: 55; to: 100; suffix: "%"; label: Prefs.tr("Непрозрачность панели", "Panel opacity") }
            Slider { key: "nimbHeight"; from: 28; to: 44; label: Prefs.tr("Высота Нимба", "Nimb height") }
            Slider { key: "nimbWidth"; from: 200; to: 324; label: Prefs.tr("Ширина Нимба", "Nimb width") }
            Slider { key: "nimbOpacity"; from: 65; to: 100; suffix: "%"; label: Prefs.tr("Непрозрачность Нимба", "Nimb opacity") }
            Slider {
                key: "nimbTime"; from: 200; to: 440; step: 10; suffix: Prefs.tr(" мс", " ms")
                label: Prefs.tr("Переход Нимба при 100%", "Nimb duration at 100%")
                enabled: Prefs.motion
            }
        }
    }
    Component {
        id: library
        ThemeLibrary {
            design: page.design; saved: page.saved
            onPreview: style => page.preview(style)
        }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.line }
    AccessibleSize {}
    Action {
        width: parent.width; idle: Theme.layer
        label: Prefs.tr("Рамка фокуса и отступы Niri", "Niri focus ring and gaps")
        icon: "window"; hint: "→"
        onClicked: Ui.settings("layout")
    }
}
