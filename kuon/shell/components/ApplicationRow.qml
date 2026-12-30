import QtQuick
import "../theme"
import "../services"

Hit {
    id: row
    required property var app
    property bool showPin: false
    readonly property bool pinned: Apps.pins.includes(app.id)
    description: app.name
    implicitHeight: 40

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height - 12
        width: 2; radius: 1
        color: Theme.rose
        visible: row.selected
    }
    AppIcon {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        size: 23
        icon: row.app.icon
    }
    Label {
        x: 46; width: parent.width - 90
        anchors.verticalCenter: parent.verticalCenter
        text: row.app.name
        font.pixelSize: 13
        color: row.selected ? Theme.glow : Theme.text
    }
    Action {
        visible: row.showPin
        activeFocusOnTab: row.activeFocusOnTab
        width: 30; height: 30
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        description: row.pinned ? Prefs.tr("Открепить", "Unpin") : Prefs.tr("В избранное", "Pin")
        icon: "pin"; iconSize: 15
        enabled: row.pinned || Apps.favorites.length < 8
        ink: row.pinned || hovered ? Theme.rose : Theme.dim
        onClicked: Apps.toggleFavorite(row.app.id)
    }
    Icon {
        visible: !row.showPin && row.selected
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        name: "enter"; ink: Theme.rose
    }
}
