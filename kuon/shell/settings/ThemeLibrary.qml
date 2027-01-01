pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: root
    required property var saved
    required property var design
    property string renaming: ""
    property string removing: ""
    property string pending: ""
    readonly property string name: title.text.trim()
    readonly property bool duplicate: saved.some(s => s.name !== renaming && s.name.toLowerCase() === name.toLowerCase())
    signal preview(var style)
    spacing: 10

    function submit() {
        if (!write.enabled) return;
        pending = renaming ? "rename" : "save";
        Personal.request("style", renaming ? {action:"rename", name:renaming, newName:name}
                                           : {action:"save", item:{name, style:design}});
    }
    function cancel() {
        if (title.input.activeFocus) root.forceActiveFocus();
        title.text = "";
        renaming = "";
        removing = "";
        pending = "";
    }
    Connections {
        target: Personal
        function onApplied(key) { if (key === "style" && root.pending) root.cancel(); }
        function onFailedChanged() { if (Personal.failed) root.pending = ""; }
    }
    Row {
        width: parent.width; spacing: 6
        Field {
            id: title
            width: parent.width - write.width - (abort.visible ? 44 : 6); height: 38
            hint: root.renaming ? Prefs.tr("Новое имя", "New name") : Prefs.tr("Имя новой темы", "New theme name")
            glyph: "pen"; input.maximumLength: 32
            onAccept: root.submit()
            onDismissed: root.cancel()
        }
        Action {
            id: write
            icon: "save"; height: 38; idle: Theme.shadow
            label: root.renaming ? Prefs.tr("Переименовать", "Rename") : Prefs.tr("Сохранить", "Save")
            enabled: !Personal.busy && root.name && !root.duplicate &&
                (root.renaming ? root.name !== root.renaming : root.saved.length < 24)
            onClicked: root.submit()
        }
        Action {
            id: abort
            visible: !!root.renaming
            icon: "close"; description: Prefs.tr("Отмена", "Cancel")
            onClicked: root.cancel()
        }
    }
    Note {
        color: root.duplicate ? Theme.rose : Theme.muted
        text: root.duplicate ? Prefs.tr("Имя уже занято", "Name already used")
            : root.saved.length >= 24 ? Prefs.tr("Сохранено 24 темы. Удалите одну, чтобы добавить новую.", "24 themes saved. Remove one to add another.")
            : Prefs.tr("Сохранится текущий образец. Нажмите на имя для просмотра.", "Save the current preview. Select a name to preview a theme.")
    }
    Repeater {
        model: root.saved
        Row {
            id: row
            required property var modelData
            readonly property bool armed: root.removing === modelData.name
            width: root.width; spacing: 6
            Hit {
                width: parent.width - rename.width - erase.width - 12; height: 42
                description: row.modelData.name
                idle: Theme.layer
                onClicked: { root.cancel(); root.preview(row.modelData.style); }
                Rectangle {
                    x: 6; y: 6; width: 46; height: 30; radius: 2
                    color: row.modelData.style.canvas; border.color: row.modelData.style.accent
                    Label { anchors.centerIn: parent; text: "Aa"; color: row.modelData.style.ink; font.weight: Font.DemiBold }
                }
                Label { x: 64; width: parent.width - 72; height: parent.height; text: row.modelData.name }
            }
            Action {
                id: rename
                icon: "pen"; height: 42; width: 40; idle: Theme.layer
                description: Prefs.tr("Переименовать", "Rename")
                onClicked: {
                    root.removing = "";
                    root.renaming = row.modelData.name;
                    title.text = root.renaming;
                    title.begin();
                    title.input.selectAll();
                }
            }
            Action {
                id: erase
                icon: "close"; height: 42; idle: row.armed ? Theme.crimson : Theme.layer
                label: row.armed ? Prefs.tr("Удалить?", "Remove?") : ""
                description: Prefs.tr("Удалить", "Remove")
                enabled: !Personal.busy
                onClicked: {
                    if (!row.armed) { root.removing = row.modelData.name; return; }
                    root.pending = "remove";
                    Personal.request("style", {action:"remove", name:root.removing});
                }
            }
        }
    }
    Action {
        width: parent.width; height: 40; icon: "archive"; idle: Theme.raised; hint: "ZIP"
        label: Prefs.tr("Импорт и экспорт через профиль", "Import and export via Profile")
        onClicked: {
            Profiles.pickPreset = root.saved.length > 0;
            Ui.settings("backups");
        }
    }
}
