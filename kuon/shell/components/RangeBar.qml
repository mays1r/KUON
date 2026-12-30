import QtQuick
import "../theme"

// A focused slider consumes arrows. Page navigation resumes on Tab.
Item {
    id: range
    required property int value
    required property int from
    required property int to
    required property string label
    required property string displayValue
    property int step: 1
    readonly property bool sliding: drag.pressed
    signal moved(int next)
    implicitHeight: 70
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.description: displayValue
    Accessible.onIncreaseAction: adjust(value + step)
    Accessible.onDecreaseAction: adjust(value - step)
    function adjust(v) { moved(Math.max(from, Math.min(to, v))); }
    Keys.onLeftPressed: adjust(value - step)
    Keys.onRightPressed: adjust(value + step)
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Home || e.key === Qt.Key_End) {
            adjust(e.key === Qt.Key_Home ? from : to);
            e.accepted = true;
        }
    }
    Rectangle {
        anchors.fill: parent; anchors.margins: -2
        visible: range.activeFocus
        color: "transparent"; border.color: Theme.rose; radius: 3
    }
    Label { x: 1; text: range.label }
    Meta {
        anchors.right: parent.right
        text: range.displayValue
        color: Theme.rose
        font.pixelSize: 14
    }
    Rectangle {
        id: rail
        x: 6; y: 39
        width: parent.width - 12
        height: 5; radius: 2; color: Theme.line
        Rectangle {
            id: fill
            width: parent.width * (range.value - range.from) / Math.max(1, range.to - range.from)
            height: parent.height; radius: 2
            color: Theme.tint
        }
        Rectangle {
            width: 10; height: 20; radius: 2
            x: fill.width - 5
            anchors.verticalCenter: parent.verticalCenter
            color: drag.pressed || range.activeFocus || drag.containsMouse ? Theme.rose : Theme.ivory
        }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: 20
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function setAt(px) {
            range.adjust(Math.round((px - rail.x) * (range.to - range.from) / rail.width) + range.from);
        }
        onPressed: e => { range.forceActiveFocus(); setAt(e.x); }
        onPositionChanged: e => { if (pressed) setAt(e.x); }
        onWheel: e => range.adjust(range.value + (e.angleDelta.y > 0 ? range.step : -range.step))
    }
}
