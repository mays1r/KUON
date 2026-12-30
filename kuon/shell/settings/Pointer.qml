import QtQuick
import "../theme"
import "../components"
import "../services"

Item {
    id: panel
    implicitHeight: pad ? 444 : 398
    property bool pad: false
    Component.onCompleted: reset()
    readonly property string device: pad ? "touchpad" : "mouse"
    readonly property var saved: Prefs.personal[device]
    property int speed: 0
    property bool adaptive: true
    function reset() {
        speed = saved?.speed ?? 0;
        adaptive = saved?.adaptive ?? true;
    }
    onVisibleChanged: if (visible) reset()
    onDeviceChanged: reset()
    onSavedChanged: reset()

    Heading {
        width: parent.width
        text: panel.pad ? Prefs.tr("Тачпад", "Touchpad") : Prefs.tr("Мышь", "Mouse")
        hint: Prefs.preview ? Prefs.tr("Предпросмотр", "Preview") : "libinput"
    }
    Row {
        y: 40; spacing: 4
        visible: Personal.touchpad
        Action {
            width: 120
            label: Prefs.tr("Мышь", "Mouse")
            selected: !panel.pad
            onClicked: panel.pad = false
        }
        Action {
            width: 120
            label: Prefs.tr("Тачпад", "Touchpad")
            selected: panel.pad
            onClicked: panel.pad = true
        }
    }
    RangeBar {
        id: slider
        x: 6; y: Personal.touchpad ? 92 : 66
        width: parent.width - 12
        label: Prefs.tr("Скорость указателя", "Pointer speed")
        displayValue: (panel.speed > 0 ? "+" : "") + panel.speed
        from: -100; to: 100; step: 5
        value: panel.speed
        onMoved: value => panel.speed = value
    }
    Toggle {
        id: accel
        anchors { top: slider.bottom; left: parent.left; right: parent.right; topMargin: 3 }
        title: Prefs.tr("Ускорение", "Acceleration")
        hint: checked ? Prefs.tr("Адаптивное", "Adaptive") : Prefs.tr("Выкл · flat", "Off · flat")
        checked: panel.adaptive
        onClicked: panel.adaptive = !panel.adaptive
    }
    Toggle {
        id: natural
        anchors { left: parent.left; right: parent.right; top: accel.bottom; topMargin: 6 }
        title: Prefs.tr("Естественная прокрутка", "Natural scrolling")
        checked: panel.pad ? Prefs.desktop.padNatural : Prefs.desktop.mouseNatural
        onClicked: Personal.request(panel.pad ? "padNatural" : "mouseNatural", !checked)
    }
    Toggle {
        id: tapping
        visible: panel.pad
        height: visible ? 46 : 0
        anchors { left: parent.left; right: parent.right; top: natural.bottom; topMargin: visible ? 5 : 0 }
        title: Prefs.tr("Касание для щелчка", "Tap to click")
        checked: Prefs.desktop.tap
        onClicked: Personal.request("tap", !checked)
    }
    Note {
        anchors { left: parent.left; right: parent.right; top: tapping.bottom; topMargin: 10 }
        wrapMode: Text.WordWrap
        font.pixelSize: 12; color: Theme.muted
        text: Prefs.preview
            ? Prefs.tr("В предпросмотре за указатель отвечает основная система. Проверьте скорость при входе в KUON.",
                       "The host controls the pointer in preview. Check its speed in a KUON login session.")
            : !Personal.touchpad ? Prefs.tr("Тачпад не обнаружен. Настройки мыши действуют при её подключении.", "No touchpad detected. Mouse settings apply when a mouse is connected.")
            : Prefs.tr("Flat даёт постоянную скорость. Восстановление убирает только настройку этого устройства в KUON.",
                       "Flat gives a constant speed. Restore removes only the KUON setting for this device.")
    }
    ApplyBar {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        changed: !panel.saved || panel.speed !== panel.saved.speed || panel.adaptive !== panel.saved.adaptive
        canReset: !!panel.saved || panel.speed !== 0 || !panel.adaptive
        onApply: Personal.request(panel.device, {speed:panel.speed, adaptive:panel.adaptive})
        onReset: { panel.speed = 0; panel.adaptive = true; Personal.request(panel.device, null); }
    }
}
