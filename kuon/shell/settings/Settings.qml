pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Frame {
    id: settings

    property int section: 0
    readonly property bool compact: height < 434
    readonly property var sections: [
        {title: Prefs.tr("Общие", "General"), icon: "globe"},
        {title: Prefs.tr("Внешний вид", "Appearance"), icon: "image"},
        {title: Prefs.tr("Мышь", "Mouse"), icon: "mouse"},
        {title: Prefs.tr("Курсор", "Cursor"), icon: "pointer"},
        {title: Prefs.tr("Обновления", "Updates"), icon: "update"},
        {title: Prefs.tr("О системе", "About"), icon: "info"}
    ]

    function reset() {
        SystemInfo.refresh();
        forceActiveFocus();
    }
    onSectionChanged: {
        Personal.message = "";
        forceActiveFocus();
    }

    Keys.onEscapePressed: Ui.close()
    Keys.onPressed: event => {
        const k = event.key;
        if (k === Qt.Key_Left || k === Qt.Key_Right) {
            section = (section + sections.length + (k === Qt.Key_Left ? -1 : 1)) % sections.length;
            forceActiveFocus();
            event.accepted = true;
        } else if (k === Qt.Key_F1) {
            Ui.toggle("keys", Ui.output);
            event.accepted = true;
        }
    }

    Item {
        id: bar
        x: 16; y: 12
        width: parent.width - 32; height: 42
        Image {
            anchors.verticalCenter: parent.verticalCenter
            source: "../assets/mark.svg"
            sourceSize: Qt.size(32, 32)
        }
        Label {
            x: 46; anchors.verticalCenter: parent.verticalCenter
            text: Prefs.tr("Настройки", "Settings")
            color: Theme.ivory; font.pixelSize: 22; font.weight: Font.Bold
        }
        Meta {
            anchors { right: dismiss.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
            text: "KUON  /  " + Prefs.version
            font.letterSpacing: 1.2
            color: Theme.rose
        }
        Action {
            id: dismiss
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            icon: "close"
            description: Prefs.tr("Закрыть", "Close")
            onClicked: Ui.close()
        }
    }
    Card {
        id: sidebar
        anchors { top: bar.bottom; topMargin: 10; left: bar.left; bottom: parent.bottom; bottomMargin: 16 }
        width: 204
        accent: Theme.dim
        Column {
            x: 12; y: 12; width: parent.width - 24; spacing: 4
            Repeater {
                model: settings.sections
                Action {
                    required property var modelData
                    required property int index
                    selected: settings.section === index
                    width: parent.width
                    height: settings.compact ? 34 : 40
                    icon: modelData.icon
                    label: modelData.title
                    onClicked: settings.section = index
                    Rectangle {
                        visible: parent.selected
                        width: 2; height: parent.height - 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.rose
                    }
                }
            }
        }

        Action {
            id: shortcut
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            height: 36
            icon: "keyboard"
            label: Prefs.tr("Сочетания клавиш", "Keyboard shortcuts")
            idle: Theme.layer; border.color: Theme.line
            ink: Theme.rose
            onClicked: Ui.toggle("keys", Ui.output)
        }
        Item {
            anchors { left: parent.left; right: parent.right; bottom: shortcut.top; margins: 12 }
            height: note.implicitHeight + 8
            visible: sidebar.height > 320 || Prefs.error || (Personal.failed && !!Personal.message)
            Meta {
                id: note
                y: 4; width: parent.width
                font.pixelSize: 11
                wrapMode: Text.Wrap
                text: Prefs.error ? Prefs.tr("Ошибка записи профиля", "Cannot write profile")
                    : Personal.message || (Prefs.preview ? Prefs.tr("Временный профиль", "Preview profile")
                                             : Prefs.tr("Профиль KUON", "KUON profile"))
                color: Prefs.error || Personal.failed ? Theme.rose : Theme.muted
            }
        }
    }
    Card {
        anchors { left: sidebar.right; leftMargin: 12; right: bar.right; top: sidebar.top; bottom: sidebar.bottom }
        Item {
            anchors.fill: parent
            anchors.margins: 16
            Language { anchors.fill: parent; visible: settings.section === 0 }
            Appearance { anchors.fill: parent; visible: settings.section === 1 }
            Pointer { anchors.fill: parent; visible: settings.section === 2 }
            Cursors { anchors.fill: parent; visible: settings.section === 3 }
            Updates { anchors.fill: parent; visible: settings.section === 4 }
            About { anchors.fill: parent; visible: settings.section === 5 }
        }
    }
}
