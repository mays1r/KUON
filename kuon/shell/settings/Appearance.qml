pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Item {
    id: page
    Heading {
        id: heading
        width: parent.width
        text: Prefs.tr("Обои", "Wallpaper")
        hint: "BLACK ARCHIVE"
    }
    Row {
        id: choices
        anchors { left: parent.left; right: parent.right; top: heading.bottom; topMargin: 14 }
        spacing: 12
        Repeater {
            model: [
                {id:"higan", title: Prefs.tr("Хиган", "Higan")},
                {id:"grid", title: Prefs.tr("Сетка", "Grid")}
            ]
            Hit {
                id: wall
                required property var modelData
                width: (choices.width - choices.spacing) / 2
                height: Math.min(164, page.height - 132)
                description: modelData.title
                idle: Theme.layer
                selected: Prefs.data.wallpaper === modelData.id
                border.color: selected || activeFocus ? Theme.rose : Theme.edge
                onClicked: Prefs.change("wallpaper", modelData.id)
                Item {
                    id: thumb
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 5 }
                    height: parent.height - 44
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: "../assets/paper.svg"
                        sourceSize: Qt.size(280, 160)
                    }
                    GridLines { anchors.fill: parent; pitch: 12 }
                    Image {
                        visible: wall.modelData.id === "higan"
                        anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: parent.width * 0.08 }
                        height: parent.height * 0.9
                        width: height
                        sourceSize: Qt.size(210, 210)
                        source: visible ? "../assets/higan.png" : ""
                        asynchronous: true
                        mipmap: true
                    }
                    Image {
                        visible: wall.modelData.id === "grid"
                        anchors.centerIn: parent
                        width: 32; height: 32
                        sourceSize: Qt.size(64, 64)
                        source: "../assets/mark.svg"
                    }
                }
                Label {
                    anchors { left: parent.left; leftMargin: 12; bottom: parent.bottom; bottomMargin: 10 }
                    font.pixelSize: 13
                    text: wall.modelData.title
                }
                Icon {
                    visible: wall.selected
                    anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 10 }
                    name: "check"; ink: Theme.rose
                }
            }
        }
    }
    Hit {
        id: animation
        anchors { top: choices.bottom; topMargin: 16; left: parent.left; right: parent.right }
        height: 56; idle: Theme.layer; border.color: activeFocus ? Theme.rose : Theme.edge
        description: Prefs.tr("Анимации", "Animations")
        onClicked: {
            Prefs.change("animations", !Prefs.motion);
            if (!Prefs.error)
                Niri.loadMotion(Prefs.motion);
        }
        Label {
            x: 14; anchors.verticalCenter: parent.verticalCenter
            text: animation.description
        }
        Meta {
            anchors { right: switcher.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: Prefs.motion ? Prefs.tr("Вкл", "On") : Prefs.tr("Выкл", "Off")
            color: Prefs.motion ? Theme.rose : Theme.muted
        }
        Rectangle {
            id: switcher
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            width: 42; height: 22; radius: 3; topRightRadius: 7
            color: Prefs.motion ? Theme.shadow : Theme.raised
            border.color: Prefs.motion ? Theme.tint : Theme.dim
            Rectangle {
                width: 14; height: 14; radius: 2
                x: Prefs.motion ? 24 : 4; y: 4
                color: Prefs.motion ? Theme.rose : Theme.muted
                Behavior on x { NumberAnimation { duration: Prefs.fast } }
            }
        }
    }
}
