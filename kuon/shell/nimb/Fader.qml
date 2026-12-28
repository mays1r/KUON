import QtQuick
import "../components"
import "../services"
import "../theme"

// Bind the public value to the device. Keep a pointer preview only during a grab.
Item {
    id: fader
    required property int value
    required property string label
    property int minimum: 0
    property bool live: true
    property int preview: 0
    signal adjusted(int pct)
    readonly property int shown: mouse.pressed ? preview : value
    implicitHeight: 34
    activeFocusOnTab: true
    Accessible.name: label
    Accessible.role: Accessible.Slider
    Accessible.description: shown + "%"
    Accessible.onIncreaseAction: step(5)
    Accessible.onDecreaseAction: step(-5)
    Keys.onLeftPressed: step(-5)
    Keys.onRightPressed: step(5)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
            adjusted(event.key === Qt.Key_Home ? minimum : 100);
            event.accepted = true;
        }
    }

    function step(delta) {
        adjusted(Math.max(minimum, Math.min(100, value + delta)));
    }

    function dragTo(x) {
        const next = Math.max(minimum, Math.min(100, Math.round(100 * (x - rail.x) / rail.width)));
        if (preview === next) return;
        preview = next;
        if (live) adjusted(next);
    }

    Rail {
        id: rail
        x: 5
        width: parent.width - 62
        height: 7
        anchors.verticalCenter: parent.verticalCenter
        fraction: fader.shown / 100
        Rectangle {
            x: Math.min(rail.width, Math.max(0, rail.width * rail.fraction)) - width / 2
            width: mouse.containsMouse || fader.activeFocus ? 10 : 7
            height: mouse.containsMouse || fader.activeFocus ? 18 : 14
            anchors.verticalCenter: parent.verticalCenter
            radius: 2
            color: fader.activeFocus || mouse.pressed ? Theme.rose : Theme.ivory
            Behavior on height { NumberAnimation { duration: Prefs.fast } }
        }
    }
    Meta {
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        text: fader.shown + "%"
        color: fader.activeFocus || mouse.containsMouse ? Theme.rose : Theme.text
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.rightMargin: 50
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: event => {
            Ui.dragging = true;
            fader.preview = fader.value;
            fader.dragTo(event.x);
        }
        onPositionChanged: event => { if (pressed) fader.dragTo(event.x); }
        onReleased: event => {
            fader.dragTo(event.x);
            if (!fader.live) fader.adjusted(fader.preview);
            Ui.dragging = false;
        }
        onCanceled: Ui.dragging = false
        onWheel: event => fader.step(event.angleDelta.y > 0 ? 4 : -4)
    }
}
