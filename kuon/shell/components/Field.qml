import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: box
    required property string hint
    property alias text: field.text
    property alias input: field
    property bool secret: false
    property string glyph: "search"
    property bool horizontalKeys: false
    signal accept()
    signal move(int delta)
    signal dismissed()

    implicitHeight: 40
    radius: 3; topRightRadius: 9
    color: Theme.layer
    border.color: field.activeFocus ? Theme.rose : Theme.line
    border.width: field.activeFocus ? 2 : 1
    function begin() { field.forceActiveFocus(); }
    Icon {
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        name: box.secret ? "wifi" : box.glyph
        ink: field.activeFocus ? Theme.rose : Theme.muted
    }
    Label {
        x: field.x; width: field.width
        anchors.verticalCenter: parent.verticalCenter
        text: box.hint; font.pixelSize: 13; color: Theme.muted
        visible: !field.text && !field.preeditText
    }
    TextInput {
        id: field
        x: 39; width: parent.width - x - (clear.visible ? 36 : 8)
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        activeFocusOnTab: true
        Accessible.name: box.hint
        font.family: Theme.sans; font.pixelSize: 14
        color: Theme.text
        selectionColor: Theme.crimson
        selectedTextColor: Theme.text
        selectByMouse: true
        echoMode: box.secret ? TextInput.Password : TextInput.Normal
        inputMethodHints: box.secret ? Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText : Qt.ImhNone
        maximumLength: box.secret ? 64 : 160
        Keys.onPressed: event => {
            const delta = Ui.tabDelta(event);
            if (delta && !box.secret) {
                event.accepted = true;
                Ui.cycleTabs(delta);
            } else if (box.horizontalKeys && !text && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                box.move(event.key === Qt.Key_Right ? 1 : -1);
                event.accepted = true;
            }
        }
        Keys.onDownPressed: box.move(1)
        Keys.onUpPressed: box.move(-1)
        Keys.onEscapePressed: box.dismissed()
        onAccepted: box.accept()
    }
    Action {
        id: clear
        visible: field.text.length > 0
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        icon: "close"; iconSize: 14; height: 28; width: 28
        description: Prefs.tr("Очистить", "Clear")
        onClicked: { field.clear(); box.begin(); }
    }
}
