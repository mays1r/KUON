pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"

Column {
    spacing: 6
    component Setting: Toggle {
        required property string option
        width: parent.width
        checked: Prefs.desktop[option]
        onClicked: Personal.request(option, !checked)
    }
    Heading { width: parent.width; text: Prefs.tr("Панель задач", "Taskbar"); hint: "36–60 px" }
    RangeBar {
        id: size
        width: parent.width
        height: 57
        from: 36; to: 60
        label: Prefs.tr("Высота панели", "Panel height")
        value: Prefs.panelHeight
        displayValue: value + " px"
        property bool changed: false
        function commit() {
            if (!changed) return;
            changed = false;
            Personal.request("panelHeight", value);
        }
        onMoved: next => {
            if (Prefs.restoring || next === value) return;
            Prefs.panelDraft = next;
            changed = true;
            if (!sliding) save.restart();
        }
        onSlidingChanged: {
            if (sliding) save.stop();
            else commit();
        }
        Timer { id: save; interval: 185; onTriggered: size.commit() }
        Component.onDestruction: commit()
    }
    Setting { option: "labels"; title: Prefs.tr("Подписи окон при наличии места", "Window titles when space permits") }
    Setting { option: "panelAccent"; title: Prefs.tr("Акцентная линия сверху", "Accent line along the top") }
    Heading { width: parent.width; text: Prefs.tr("Рабочие столы", "Workspaces"); hint: Prefs.mod + "+1…9" }
    Toggle {
        width: parent.width
        title: Prefs.tr("Все столы", "Show all workspaces")
        checked: !Prefs.desktop.occupiedOnly
        onClicked: Personal.request("occupiedOnly", checked)
    }
    Heading { width: parent.width; text: Prefs.tr("Часы", "Clock") }
    Setting { option: "showDate"; title: Prefs.tr("Дата рядом со временем", "Show date next to time") }
    Setting { option: "twelveHour"; title: Prefs.tr("12-часовой формат", "12-hour clock") }
}
