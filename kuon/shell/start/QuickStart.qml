pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Frame {
    id: menu
    signal catalog()
    signal typeToSearch(string text)
    property int current: 0
    readonly property var actions: [
        {id:"search", icon:"search", label:Prefs.tr("Поиск", "Search"), hint:Prefs.mod + "+Space"},
        {id:"terminal", icon:"terminal", label:Prefs.tr("Терминал", "Terminal"), hint:Prefs.mod + "+" + Prefs.desktop.terminalKey},
        {id:"files", icon:"folder", label:Prefs.tr("Файлы", "Files"), hint:Prefs.remappedE ? "" : Prefs.mod + "+E"},
        {id:"browser", icon:"globe", label:Prefs.tr("Браузер", "Browser"), hint:Prefs.mod + "+" + Prefs.desktop.browserKey},
        {id:"catalog", icon:"grid", label:Prefs.tr("Все приложения", "All applications"), next:true},
        {id:"home", icon:"settings", label:Prefs.tr("Настройки", "Settings"), hint:Prefs.settingsShortcut, line:true},
        {id:"wallpaper", icon:"image", label:Prefs.tr("Обои", "Wallpaper")},
        {id:"updates", icon:"update", label:Prefs.tr("Обновления", "Updates")},
        {id:"power", icon:"power", label:Prefs.tr("Питание", "Power"), next:true, line:true}
    ]
    readonly property bool shortMenu: height < 400
    readonly property int header: shortMenu ? 44 : 59
    readonly property int rowHeight: Math.floor((height - header - 28) / actions.length)
    function reset() {
        power.reset();
        current = 0;
        forceActiveFocus();
    }
    function run(id) {
        switch (id) {
        case "search": Ui.open("search", Ui.output); break;
        case "catalog": catalog(); break;
        case "power": forceActiveFocus(); power.open(); break;
        case "terminal": case "browser": case "files": Apps.openDefault(id); break;
        default: Ui.settings(id, Ui.output);
        }
    }
    Keys.onPressed: event => {
        const k = event.key;
        const n = actions.length;
        if (power.shown) power.handle(k === Qt.Key_Space ? Qt.Key_Return : k);
        else if (k === Qt.Key_Escape) Ui.close();
        else if (k === Qt.Key_Up || k === Qt.Key_Backtab) current = (current + n - 1) % n;
        else if (k === Qt.Key_Down || k === Qt.Key_Tab) current = (current + 1) % n;
        else if (k === Qt.Key_Home) current = 0;
        else if (k === Qt.Key_End) current = n - 1;
        else if (k === Qt.Key_Enter || k === Qt.Key_Return || k === Qt.Key_Space
                 || (k === Qt.Key_Right && actions[current].next)) run(actions[current].id);
        else if (event.text && event.text.trim() && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
            typeToSearch(event.text);
        else return;
        event.accepted = true;
    }

    Rectangle {
        x: 1; y: 3; width: menu.width - 2; height: menu.header - 9
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.selected }
            GradientStop { position: 1; color: Theme.layer }
        }
        Image {
            x: 12; anchors.verticalCenter: parent.verticalCenter
            source: "../assets/mark.svg"
            sourceSize: menu.shortMenu ? Qt.size(24, 24) : Qt.size(30, 30)
        }
        Label {
            x: menu.shortMenu ? 44 : 51
            anchors.verticalCenter: parent.verticalCenter
            text: "KUON"; font.pixelSize: 18; font.weight: Font.ExtraBold
            font.letterSpacing: 1.7; color: Theme.ivory
        }
        Meta {
            anchors { right: parent.right; rightMargin: 15; verticalCenter: parent.verticalCenter }
            text: "BLACK ARCHIVE"
            color: Theme.rose; font.pixelSize: 10; font.letterSpacing: 1.5
        }
        Rectangle { width: parent.width; height: 1; color: Theme.line; anchors.bottom: parent.bottom }
    }

    Column {
        x: 8; y: menu.header; width: menu.width - 16
        enabled: !power.shown
        Repeater {
            model: menu.actions
            Item {
                id: row
                required property int index
                required property var modelData
                width: parent.width
                height: menu.rowHeight + (modelData.line ? 10 : 0)
                Rectangle {
                    visible: !!row.modelData.line
                    x: 6; y: 4; width: row.width - 12; height: 1
                    color: Theme.line
                }
                Action {
                    anchors.bottom: parent.bottom
                    width: parent.width; height: menu.rowHeight - 1
                    label: row.modelData.label
                    icon: row.modelData.icon
                    hint: row.modelData.hint || ""
                    selected: row.index === menu.current
                    activeFocusOnTab: false
                    ink: selected || row.modelData.id === "power" ? Theme.rose : Theme.ivory
                    onHoveredChanged: if (hovered && menu.visible) menu.current = row.index
                    onClicked: menu.run(row.modelData.id)
                    Rectangle {
                        visible: parent.selected
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2; height: parent.height - 8; color: Theme.rose
                    }
                    Icon {
                        visible: !!row.modelData.next
                        name: "chevron"; rotation: 90; size: 14; ink: Theme.rose
                        anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }
    Power {
        id: power
        anchors.fill: parent
        onShownChanged: if (!shown && menu.visible) menu.forceActiveFocus()
    }
}
