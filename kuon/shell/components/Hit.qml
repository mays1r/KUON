import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: hit

    property string description: ""
    property bool selected: false
    property color idle: "transparent"
    property color hoverColor: Theme.hover
    readonly property bool hovered: mouse.containsMouse
    readonly property bool pressed: mouse.pressed
    signal clicked()

    implicitWidth: 32
    implicitHeight: 32
    activeFocusOnTab: enabled
    radius: Theme.corner(3)
    topRightRadius: Theme.corner(7)
    color: pressed ? Theme.shadow : hovered || activeFocus ? hoverColor : selected ? Theme.selected : idle
    border.width: activeFocus ? Math.max(2, Theme.stroke) : Theme.stroke
    border.color: activeFocus ? Theme.rose : "transparent"
    opacity: enabled ? 1 : 0.45
    Behavior on color { ColorAnimation { duration: hit.visible ? Prefs.fast : 0 } }
    transform: Translate {
        y: hit.pressed && Prefs.motion ? 1.5 : 0
        Behavior on y { NumberAnimation { duration: Prefs.motion ? 84 : 0; easing.type: Easing.OutQuad } }
    }
    Accessible.role: Accessible.Button
    Accessible.name: description
    Accessible.onPressAction: if (enabled) clicked()

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: hit.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: hit.clicked()
    }
}
