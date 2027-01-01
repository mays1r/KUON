pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

Column {
    id: colors
    required property var design
    required property int revision
    signal edited(string key, string value)
    property string key: "accent"
    property string hex: (design[key] || "#000000").toLowerCase()
    readonly property bool valid: /^#[a-f0-9]{6}$/.test(hex)
    readonly property var channels: valid ? [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16)) : [0, 0, 0]
    readonly property real light: (299 * channels[0] + 587 * channels[1] + 114 * channels[2]) / 1000
    readonly property bool readable: valid && (key === "canvas" ? light <= 55 : light >= (key === "ink" ? 177 : 120))
    spacing: 10
    function reflect() {
        hex = design[key] || "#000000";
        code.text = hex.toUpperCase();
    }
    function change(raw) {
        hex = (raw.startsWith("#") ? raw : "#" + raw).toLowerCase();
        if (readable) edited(key, hex);
    }
    function tune(i, v) {
        const c = channels.slice();
        c[i] = v;
        const value = "#" + c.map(n => n.toString(16).padStart(2, "0")).join("");
        code.text = value.toUpperCase();
        change(value);
    }
    onRevisionChanged: if (code) reflect()
    Component.onCompleted: reflect()

    Row {
        spacing: 7
        Repeater {
            model: ["accent", "canvas", "ink"]
            Hit {
                id: option
                required property string modelData
                required property int index
                height: 44; width: Math.floor((colors.width - 14) / 3)
                selected: colors.key === modelData
                description: Prefs.ru ? ["Акцент", "Фон", "Текст"][index] : ["Accent", "Background", "Text"][index]
                idle: Theme.layer; border.color: activeFocus || selected ? Theme.rose : Theme.edge
                onClicked: { colors.key = modelData; colors.reflect(); }
                Rectangle {
                    x: 10; y: 11; width: 22; height: 22; radius: 2; topRightRadius: 7
                    color: colors.design[option.modelData] || Theme.layer
                    border.color: Theme.dim
                }
                Label {
                    x: 42; width: parent.width - 48; height: parent.height
                    text: option.description; font.pixelSize: 13
                }
            }
        }
    }
    Row {
        width: parent.width; spacing: 10
        Rectangle {
            width: 40; height: 40; color: colors.valid ? colors.hex : Theme.layer
            radius: 2; topRightRadius: Theme.corner(10)
            border.color: Theme.line
        }
        Field {
            id: code
            width: 145; height: 40; hint: "#RRGGBB"; glyph: "pen"
            input.maximumLength: 7
            input.font.family: Theme.mono
            input.onTextEdited: colors.change(text.trim())
            onDismissed: { colors.reflect(); colors.forceActiveFocus(); }
        }
        Note {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 205; font.pixelSize: 12
            color: colors.readable ? Theme.muted : Theme.rose
            text: !colors.valid ? Prefs.tr("Шесть знаков HEX", "Six HEX digits")
                : !colors.readable ? colors.key === "canvas" ? Prefs.tr("Выберите более тёмный фон", "Choose a darker background")
                                                          : Prefs.tr("Выберите более светлый тон", "Choose a lighter tone")
                : Prefs.tr("Настройка каналов RGB", "Mix RGB channels")
        }
    }
    Repeater {
        model: 3
        RangeBar {
            required property int index
            width: colors.width; height: 49
            from: 0; to: 255; value: colors.channels[index]
            label: Prefs.ru ? ["Красный", "Зелёный", "Синий"][index] : ["Red", "Green", "Blue"][index]
            displayValue: String(value)
            onMoved: n => colors.tune(index, n)
        }
    }
}
