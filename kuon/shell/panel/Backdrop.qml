import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"
import "../services"

// QS creates its platform-specific PanelWindow at runtime. The shipped
// tooling metadata describes the abstract interface.
PanelWindow { // qmllint disable uncreatable-type
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "kuon-paper"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    color: Theme.bg

    Image {
        anchors.fill: parent
        source: "../assets/paper.svg"
        sourceSize: Qt.size(width, height)
        fillMode: Image.Stretch
    }
    GridLines { anchors.fill: parent }

    Item {
        id: plate
        width: Math.min(parent.width * 0.485, parent.height * 0.81)
        height: width
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -Theme.panelHeight * 0.25
        x: parent.width * 0.715 - width / 2
        visible: Prefs.data.wallpaper === "higan"

        Image {
            anchors.fill: parent
            source: plate.visible ? "../assets/higan.png" : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            mipmap: true
            opacity: 0.86
        }
        Column {
            anchors { right: parent.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 16
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 1
                height: Math.round(plate.height * 0.12)
                color: Theme.dim
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Theme.hasKanji ? "久\n遠" : "K"
                font.family: Theme.jp
                font.pixelSize: Math.max(32, Math.round(plate.height * 0.063))
                font.weight: Font.Light
                color: "#bda5ac"
            }
            Rectangle {
                width: 5; height: 5
                rotation: 45
                anchors.horizontalCenter: parent.horizontalCenter
                color: Theme.crimson
            }
            Item {
                width: 18
                height: vertical.implicitWidth
                anchors.horizontalCenter: parent.horizontalCenter
                Meta {
                    id: vertical
                    anchors.centerIn: parent
                    rotation: 90
                    text: "BLACK ARCHIVE"
                    color: "#ac808e"
                    font.pixelSize: 11
                    font.letterSpacing: 3
                }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        visible: !plate.visible
        spacing: 16
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: "../assets/mark.svg"
            sourceSize: Qt.size(92, 92)
            opacity: 0.8
        }
        Meta {
            text: Theme.hasKanji ? "KUON  /  久遠" : "KUON"
            font.letterSpacing: 4
            color: Theme.rose
        }
    }
}
