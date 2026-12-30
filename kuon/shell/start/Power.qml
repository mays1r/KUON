pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

Rectangle {
    id: root
    color: "#b30b0a0c"
    property bool shown: false
    visible: shown || opacity > 0
    enabled: shown
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Prefs.duration; easing.type: Easing.InOutCubic } }

    readonly property var options: [
        {id:"logout", name:Prefs.preview ? Prefs.tr("Выйти из просмотра", "Exit preview") : Prefs.tr("Завершить сеанс", "Log out")},
        {id:"reboot", name:Prefs.tr("Перезагрузить", "Restart")},
        {id:"poweroff", name:Prefs.tr("Выключить", "Power off")}
    ].filter(item => item.id === "logout" || SystemInfo.power.includes(item.id))
    property int selected: 0
    property int confirming: -1

    function reset() {
        shown = false;
        selected = 0;
        confirming = -1;
        SystemInfo.powerError = "";
    }
    function open() {
        reset();
        shown = true;
    }
    function choose(index) {
        if (confirming < 0) {
            confirming = index;
            selected = 0;
        } else if (index === 0) {
            reset();
        } else {
            SystemInfo.confirm(options[confirming].id);
        }
    }
    function handle(key) {
        const count = confirming < 0 ? options.length : 2;
        if (key === Qt.Key_Escape)
            reset();
        else if (key === Qt.Key_Up || key === Qt.Key_Left)
            selected = (selected + count - 1) % count;
        else if (key === Qt.Key_Down || key === Qt.Key_Right || key === Qt.Key_Tab)
            selected = (selected + 1) % count;
        else if (key === Qt.Key_Return || key === Qt.Key_Enter)
            choose(selected);
    }

    MouseArea { anchors.fill: parent; onClicked: root.reset() }
    Card {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: Math.round((1 - root.opacity) * 18)
        width: Math.min(parent.width - 24, 348)
        height: column.height + 32
        accent: Theme.crimson
        MouseArea { anchors.fill: parent }
        Column {
            id: column
            x: 16; y: 16; width: parent.width - 32; spacing: 6
            Heading {
                width: parent.width
                text: root.confirming < 0 ? Prefs.tr("Сеанс", "Session") : root.options[root.confirming].name + "?"
            }
            Repeater {
                model: root.confirming < 0 ? root.options : [
                    {id:"close", name:Prefs.tr("Отмена", "Cancel")},
                    {id:"power", name:Prefs.tr("Подтвердить", "Confirm")}]
                Action {
                    required property var modelData
                    required property int index
                    width: parent.width
                    label: modelData.name
                    icon: modelData.id === "poweroff" ? "power" : modelData.id
                    selected: root.selected === index
                    onClicked: root.choose(index)
                }
            }
            Label {
                width: parent.width; visible: !!text
                text: SystemInfo.powerError
                font.pixelSize: 12; color: Theme.rose
            }
        }
    }
}
