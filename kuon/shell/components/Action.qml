import QtQuick
import "../theme"

Hit {
    id: root
    property string icon: ""
    property string label: ""
    property string hint: ""
    property color ink: selected || hovered ? Theme.rose : Theme.text
    property int iconSize: 18
    property int inset: 10
    description: label
    implicitWidth: label ? Math.ceil(caption.implicitWidth) + 2 * inset + (icon ? 28 : 0) + (hint ? key.implicitWidth + 12 : 0) : 32
    implicitHeight: 34
    Icon {
        x: root.label ? root.inset : (parent.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        size: root.iconSize
        name: root.icon
        visible: !!name
        ink: root.ink
    }
    Label {
        id: caption
        anchors.verticalCenter: parent.verticalCenter
        x: root.inset + (root.icon ? root.iconSize + 10 : 0)
        width: Math.max(0, key.x - x - (root.hint ? 8 : 0))
        text: root.label
        font.pixelSize: 13
        color: root.ink
    }
    Meta {
        id: key
        anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: root.inset }
        text: root.hint
        font.pixelSize: 11
    }
}
