import QtQuick
import "../services"
import "../theme"

Hit {
    id: toggle
    required property bool checked
    property string title: ""
    property string hint: checked ? Prefs.tr("Вкл", "On") : Prefs.tr("Выкл", "Off")
    height: Math.max(48, caption.implicitHeight + 12)
    description: title
    idle: Theme.layer
    border.color: activeFocus ? Theme.rose : Theme.edge
    Note {
        id: caption
        color: Theme.text; font.pixelSize: 14
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter; right: status.left; rightMargin: 8 }
        text: toggle.title
    }
    Meta {
        id: status
        anchors { right: track.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        text: toggle.hint
        color: toggle.checked ? Theme.rose : Theme.muted
    }
    Rectangle {
        id: track
        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        width: 42; height: 22; radius: 3; topRightRadius: 7
        color: toggle.checked ? Theme.shadow : Theme.raised
        border.color: toggle.checked ? Theme.tint : Theme.dim
        Rectangle {
            width: 14; height: 14; radius: 2
            x: toggle.checked ? 24 : 4; y: 4
            color: toggle.checked ? Theme.rose : Theme.ivory
            Behavior on x { NumberAnimation { duration: Prefs.fast; easing.type: Easing.OutCubic } }
        }
    }
}
