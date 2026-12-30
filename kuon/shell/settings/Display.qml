pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 12
    property string selected: Ui.output
    readonly property var monitor: Displays.outputs.find(o => o.name === selected) || Displays.outputs[0] || null
    readonly property var modes: monitor?.modes || []
    readonly property var current: modes[monitor?.current_mode] || null
    readonly property var logical: monitor?.logical || null
    readonly property bool editable: !!current && !!logical && !Prefs.preview && !Displays.pending
    property int picked: -1
    property string rotate: ""
    property real ratio: 1
    readonly property var rotations: ["Normal", "90", "180", "270", "Flipped", "Flipped90", "Flipped180", "Flipped270"]
    readonly property var scales: [1, 1.25, 1.5, 1.75, 2, 2.5, 3]
    readonly property var next: modes[picked]
    readonly property bool valid: !!next && (["90","270","Flipped90","Flipped270"].includes(rotate)
        ? next.height / ratio >= 600 && next.width / ratio >= 400
        : next.width / ratio >= 600 && next.height / ratio >= 400)
    function reset() {
        picked = monitor?.current_mode ?? -1;
        rotate = logical?.transform ?? "";
        ratio = logical?.scale || 1;
    }
    function modeLabel(m) {
        if (!m) return "—";
        const hz = m.refresh_rate ? "  ·  " + Number((m.refresh_rate / 1000).toFixed(3)) + Prefs.tr(" Гц", " Hz") : "";
        return m.width + " × " + m.height + hz;
    }
    onMonitorChanged: reset()
    Component.onCompleted: {
        reset();
        Displays.refresh();
        Night.check();
        SystemInfo.readBrightness();
    }
    Heading {
        width: parent.width
        text: Prefs.tr("Мониторы", "Monitors")
        hint: "NIRI  /  " + String(Displays.outputs.length).padStart(2, "0")
    }
    Row {
        width: parent.width; spacing: 10
        Choice {
            width: parent.width - 46
            values: Displays.outputs.map(o => o.name)
            current: page.monitor?.name || ""
            onPicked: name => page.selected = name
        }
        Action {
            icon: "update"; description: Prefs.tr("Перечитать устройства", "Refresh devices")
            onClicked: { Displays.refresh(); Night.check(); SystemInfo.readBrightness(); }
        }
    }
    Note {
        visible: !page.logical || !page.current
        text: !Displays.available ? Prefs.tr("Мониторы Niri недоступны.", "Niri outputs unavailable.")
             : Prefs.tr("Нет активного режима.", "No active mode.")
    }
    Card {
        visible: !!page.logical
        width: parent.width; height: Math.max(86, details.height + 28)
        color: Theme.layer
        Rectangle {
            x: 16; anchors.verticalCenter: parent.verticalCenter
            width: Math.min(82, 52 * (page.logical?.width || 1) / (page.logical?.height || 1))
            height: Math.min(55, width * (page.logical?.height || 1) / (page.logical?.width || 1))
            color: Theme.selected; radius: 3; border.color: Theme.tint
            GridLines { anchors.fill: parent; pitch: 10 }
            Meta { anchors.centerIn: parent; text: "0" + (Displays.outputs.indexOf(page.monitor) + 1); color: Theme.rose }
        }
        Column {
            id: details
            x: 116; width: parent.width - x - 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Note {
                text: [page.monitor?.make, page.monitor?.model].filter(v => v && v !== "Unknown").join("  ·  ") || page.monitor?.name || "—"
                color: Theme.text; font.pixelSize: 16; font.weight: Font.DemiBold
            }
            Note { text: page.modeLabel(page.current) + "  ·  " + Math.round((page.logical?.scale || 1) * 100) + "%" }
        }
    }
    Picker {
        title: Prefs.tr("Разрешение и частота", "Resolution & refresh rate")
        labels: page.modes.map(m => page.modeLabel(m) + (m.is_preferred ? "  ★" : ""))
        index: page.picked
        enabled: page.editable && !page.monitor?.is_custom_mode && labels.length > 1
        onChange: i => page.picked = i
    }
    Row {
        width: parent.width; spacing: 9
        Picker {
            width: Math.floor((parent.width - 9) / 2)
            title: Prefs.tr("Масштаб", "Scale")
            labels: page.scales.map(v => Math.round(100 * v) + "%")
            index: page.scales.indexOf(page.ratio)
            enabled: page.editable
            onChange: i => page.ratio = page.scales[i]
        }
        Picker {
            width: Math.floor((parent.width - 9) / 2)
            title: Prefs.tr("Ориентация", "Orientation")
            labels: ["0°", "90°", "180°", "270°", "↔ 0°", "↔ 90°", "↔ 180°", "↔ 270°"]
            index: page.rotations.indexOf(page.rotate)
            enabled: page.editable && !page.monitor?.is_custom_mode
            onChange: i => page.rotate = page.rotations[i]
        }
    }
    Action {
        visible: !Prefs.preview
        label: Prefs.tr("Проверить режим", "Test display mode")
        icon: "window"; hint: "15 s"; idle: Theme.shadow; width: parent.width
        enabled: page.editable && page.valid && (page.picked !== page.monitor.current_mode
            || page.ratio !== page.logical.scale || page.rotate !== page.logical.transform)
        onClicked: Displays.apply(page.monitor.name, {mode:[page.next.width, page.next.height, page.next.refresh_rate],
                                                        rotation:page.rotate, scale:page.ratio})
    }
    Note {
        visible: !!text
        text: Prefs.preview ? Prefs.tr("В предпросмотре доступно только чтение параметров вложенного экрана.", "Preview shows the nested display in read-only mode.")
             : Displays.result ? Displays.result
            : page.monitor?.is_custom_mode ? Prefs.tr("Произвольный режим. Можно менять только масштаб.", "Only scaling is available for a custom mode.")
             : page.editable && !page.valid ? Prefs.tr("Слишком мало места. Уменьшите масштаб.", "Not enough space. Choose a smaller scale.") : Displays.result
        color: Theme.rose
    }
    Heading { width: parent.width; text: Prefs.tr("Яркость и цвет", "Brightness & colour") }
    RangeBar {
        visible: !!SystemInfo.light
        width: parent.width
        label: Prefs.tr("Подсветка", "Backlight") + "  /  " + (SystemInfo.light?.device || "")
        value: SystemInfo.light?.value ?? 1
        displayValue: value + "%"
        from: 1; to: 100; step: 5
        onMoved: v => SystemInfo.setBrightness(v)
    }
    Note {
        visible: !SystemInfo.light
        text: Prefs.preview ? Prefs.tr("Яркость и ночной свет доступны только в сеансе KUON.", "Brightness and night light require a KUON login.")
            : SystemInfo.lightError ? Prefs.tr("Не удалось изменить яркость. Проверьте права доступа.", "Could not set brightness. Check access permissions.")
            : Prefs.tr("Нет доступной подсветки через brightnessctl.", "No backlight available through brightnessctl.")
    }
    Choice {
        visible: !Prefs.preview && Night.available
        enabled: !Night.busy
        title: Prefs.tr("Ночной свет на всех экранах", "Night light on all outputs")
        values: [0, 1, 2, 3]; current: Night.level
        labels: Prefs.ru ? ["Выкл", "Мягкий", "Тёплый", "Глубокий"] : ["Off", "Mild", "Warm", "Deep"]
        onPicked: v => Night.choose(v)
    }
    Note {
        visible: !Prefs.preview && !Night.available
        text: Night.busy ? Prefs.tr("Проверка гаммы…", "Checking gamma…")
            : Prefs.tr("Ночной свет недоступен. Управление гаммой занято или не поддерживается.", "Night light unavailable. Gamma control is busy or unsupported.")
    }
    Action {
        visible: !Night.available && !!Prefs.desktop.night
        label: Prefs.tr("Не включать ночной свет при входе", "Disable night light at login")
        onClicked: Personal.request("night", 0)
    }
}
