pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"

Column {
    id: panel
    spacing: 10
    property string theme: ""
    property string systemChoice: ""
    property int size: 24
    readonly property var saved: Prefs.personal.cursor
    readonly property int variant: Personal.variants.indexOf(theme)
    readonly property int index: Personal.themes.indexOf(systemChoice)
    readonly property int extent: Math.min(size, Math.floor((width - 28) / 7))
    readonly property bool changed: theme !== saved?.theme || size !== saved?.size

    function select(name, pixels) {
        theme = name;
        size = pixels;
        if (Personal.themes.includes(name)) systemChoice = name;
        Personal.preview(theme, size);
    }
    function reset() {
        const old = saved?.theme || Quickshell.env("XCURSOR_THEME") || "";
        systemChoice = Personal.themes.includes(old) ? old : (Personal.themes[0] || "");
        const choice = Personal.variants.includes(old) ? old : systemChoice || Personal.variants[0] || "";
        const px = Number(Quickshell.env("XCURSOR_SIZE") || 24);
        select(choice, saved?.size ?? (Personal.sizes.includes(px) ? px : 24));
    }
    Component.onCompleted: Personal.listThemes()
    onSavedChanged: if (visible && Personal.variants.length) reset()
    Connections {
        target: Personal
        function onThemesChanged() { if (panel.visible) panel.reset(); }
    }

    Heading {
        width: parent.width
        text: Prefs.tr("Курсор", "Cursor")
        hint: panel.theme
    }
    Row {
        spacing: 6
        Repeater {
            model: Personal.variants.concat([""])
            Hit {
                id: choice
                required property string modelData
                required property int index
                readonly property bool system: !modelData
                width: Math.floor((panel.width - 18) / 4); height: 40
                selected: system ? panel.variant < 0 : panel.theme === modelData
                enabled: !system || !!panel.systemChoice
                idle: Theme.layer
                border.color: selected || activeFocus ? Theme.rose : Theme.line
                description: Prefs.ru ? ["Архив", "Жемчуг", "Иней", "Система"][index] : ["Archive", "Pearl", "Frost", "System"][index]
                onClicked: panel.select(modelData || panel.systemChoice, panel.size)
                Rectangle {
                    visible: !choice.system
                    x: 10; y: 12; width: 16; height: 16
                    color: ["#111013", "#f9f0e6", "#101f30", "transparent"][choice.index]
                    border.color: choice.index === 1 ? "#a3375a" : "#e9dfd6"
                    radius: 2; topRightRadius: 7
                    Rectangle {
                        x: 3; y: 3; width: 3; height: 10
                        color: ["#e89ab1", "#a3375a", "#68d6ff", "transparent"][choice.index]
                    }
                }
                Label {
                    x: choice.system ? 4 : 34; height: parent.height; width: parent.width - x - 5
                    text: choice.description
                    color: choice.selected ? Theme.rose : Theme.text
                    font.pixelSize: 13; minimumPixelSize: 10; fontSizeMode: Text.HorizontalFit
                    horizontalAlignment: choice.system ? Text.AlignHCenter : Text.AlignLeft
                }
            }
        }
    }
    Row {
        width: parent.width; spacing: 6
        Action {
            id: previous
            height: 32; width: 38
            icon: "arrow"; rotation: 180; idle: Theme.raised
            enabled: panel.index > 0
            description: Prefs.tr("Предыдущий пакет", "Previous pack")
            onClicked: panel.select(Personal.themes[panel.index - 1], panel.size)
        }
        Label {
            height: 32; width: panel.width - 88
            text: panel.variant >= 0 ? "KUON    /    BLACK ARCHIVE    ·    " + panel.theme.slice(5)
                                     : panel.systemChoice || "—"
            color: Theme.muted; font.pixelSize: 13; font.family: Theme.mono
            horizontalAlignment: Text.AlignHCenter
        }
        Action {
            height: 32; width: 38
            icon: "arrow"; idle: Theme.raised
            description: Prefs.tr("Следующий пакет", "Next pack")
            enabled: panel.index + 1 < Personal.themes.length
            onClicked: panel.select(Personal.themes[panel.index + 1], panel.size)
        }
        visible: panel.variant < 0
    }
    Column {
        spacing: 1
        width: parent.width
        Repeater {
            model: ["#eae6e3", "#111013"]
            Rectangle {
                id: sample
                required property string modelData
                required property int index
                color: modelData; width: panel.width; height: 70
                border.color: Theme.line
                topRightRadius: !index ? Theme.corner(13) : 0
                bottomLeftRadius: index ? Theme.corner(6) : 0
                Row {
                    anchors.centerIn: parent
                    Repeater {
                        model: Personal.frames
                        Item {
                            required property string modelData
                            width: Math.floor((panel.width - 22) / Math.max(1, Personal.frames.length))
                            height: 68
                            Image {
                                anchors.centerIn: parent
                                width: panel.extent; height: panel.extent
                                fillMode: Image.PreserveAspectFit
                                cache: false
                                source: parent.modelData
                            }
                        }
                    }
                }
                Meta {
                    visible: Personal.previewError
                    anchors.centerIn: parent
                    color: sample.index ? "#eae6e3" : "#111013"
                    text: Prefs.tr("Пакет недоступен", "Pack unavailable")
                }
            }
        }
    }
    RangeBar {
        width: parent.width; height: 55
        label: Prefs.tr("Размер", "Size")
        displayValue: panel.size + " px"
        enabled: !!panel.theme
        from: 0; to: Personal.sizes.length - 1
        value: Math.max(0, Personal.sizes.indexOf(panel.size))
        onMoved: index => {
            if (Personal.sizes[index] !== panel.size) panel.select(panel.theme, Personal.sizes[index]);
        }
    }
    Note {
        width: parent.width
        text: Personal.previewError
            ? Prefs.tr("Проверьте наличие librsvg и libXcursor.", "Check that librsvg and libXcursor are installed.")
            : Prefs.tr("Только в KUON. Некоторым приложениям нужен перезапуск или повторный вход.",
                       "KUON only. Some apps need to restart or wait for a new login.")
    }
    ApplyBar {
        width: parent.width
        changed: !!Personal.frames.length && !!panel.theme && panel.changed
        canReset: !!panel.saved
        onApply: Personal.request("cursor", {theme:panel.theme, size:panel.size})
        onReset: Personal.request("cursor", null)
    }
}
