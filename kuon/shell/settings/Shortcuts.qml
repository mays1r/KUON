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
        hint: Prefs.preview ? Prefs.tr("Просмотр · Mod = Alt", "Preview · Mod = Alt") : "Mod = Win"
    }
    Label {
        id: tap
        anchors { top: heading.bottom; topMargin: 8; left: parent.left; right: parent.right }
        text: Prefs.winTap
            ? Prefs.tr("Win открывает Пуск при отпускании.", "Release Win alone to open Start.")
            : Prefs.tr("Одиночный Win недоступен. Пуск — ", "Win alone is unavailable. Start — ")
                + Prefs.mod + "+A / KUON"
        font.pixelSize: 12
        color: Theme.ivory
        wrapMode: Text.WordWrap
    }
    Label {
        id: navigation
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        text: Prefs.tr("← → разделы     ↑ ↓ список     Esc закрыть", "← → sections     ↑ ↓ list     Esc close")
        font.pixelSize: 12
        color: Theme.muted
    }

    ListView {
        id: list
        readonly property real rowHeight: height / Math.max(1, Math.round(height / 36))
        snapMode: ListView.SnapToItem
        anchors { top: tap.bottom; topMargin: 6; left: parent.left; right: parent.right; rightMargin: 10; bottom: navigation.top; bottomMargin: 8 }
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
