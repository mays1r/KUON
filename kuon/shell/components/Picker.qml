import QtQuick
import "../services"
import "../theme"

// Cycle through a finite list. The current value is always read back from the owner.
Hit {
    id: row
    required property string title
    required property var labels
    required property int index
    signal change(int next)
    description: title + " · " + value.text
    width: parent.width
    height: Math.max(54, caption.implicitHeight + 16)
    idle: Theme.layer
    border.color: activeFocus ? Theme.rose : Theme.edge
    function step(delta) {
        const n = labels.length;
        if (n) change(index < 0 ? 0 : (index + delta + n) % n);
    }
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    onClicked: step(1)
    Column {
        id: caption
        x: 14; width: parent.width - 104
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Note { text: row.title; font.pixelSize: 12 }
        Note {
            id: value
            text: String(row.labels[row.index] ?? "—")
            color: Theme.ivory; font.weight: Font.Medium
        }
    }
    Row {
        anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
        spacing: 4
        Action {
            icon: "chevron"; rotation: -90; idle: Theme.raised
            activeFocusOnTab: false
            description: Prefs.tr("Назад", "Previous")
            enabled: row.labels.length > 1
            onClicked: { row.forceActiveFocus(); row.step(-1); }
        }
        Action {
            icon: "chevron"; rotation: 90; idle: Theme.raised
            activeFocusOnTab: false
            description: Prefs.tr("Далее", "Next")
            enabled: row.labels.length > 1
            onClicked: { row.forceActiveFocus(); row.step(1); }
        }
    }
}
