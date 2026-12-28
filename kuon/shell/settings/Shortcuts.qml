pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"
import "Bindings.js" as Bindings

Item {
    id: page
    function scroll(direction) {
        list.contentY = Math.max(0, Math.min(list.contentHeight - list.height, list.contentY + direction * list.rowHeight));
    }
    Heading {
        id: heading
        width: parent.width
        text: Prefs.tr("Горячие клавиши", "Shortcuts")
        hint: Prefs.preview ? "Mod = Alt" : "Mod = Win"
    }

    ListView {
        id: list
        readonly property real rowHeight: height / Math.max(1, Math.round(height / 36))
        snapMode: ListView.SnapToItem
        anchors { top: heading.bottom; topMargin: 8; left: parent.left; right: parent.right; rightMargin: 10; bottom: parent.bottom }
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: SystemInfo.keys
        delegate: Item {
            id: binding
            required property var modelData
            width: list.width
            height: Math.max(list.rowHeight, action.implicitHeight + 10)
            Label {
                id: action
                x: 4; width: parent.width - hotkey.width - 16
                anchors.verticalCenter: parent.verticalCenter
                text: Bindings.label(binding.modelData.key, Prefs.ru)
                wrapMode: Text.WordWrap
                font.pixelSize: 13
            }
            Meta {
                id: hotkey
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: Bindings.display(binding.modelData.combos, Prefs.mod)
                color: Theme.rose
            }
            Rectangle {
                anchors.bottom: parent.bottom
                height: 1; width: parent.width; color: Theme.edge
            }
        }
    }
    ScrollMark {
        anchors { top: list.top; bottom: list.bottom; right: parent.right }
        view: list
    }
}
