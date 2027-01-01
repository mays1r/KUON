import QtQuick
import "../components"
import "../theme"
import "../services"

Card {
    id: head
    readonly property bool compact: height < 128
    accent: Theme.tint
    border.color: Theme.classic ? "#46333f" : Theme.line
    topRightRadius: 22
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Theme.classic ? "#231720" : Theme.selected }
        GradientStop { position: 0.56; color: Theme.classic ? "#141216" : Theme.layer }
        GradientStop { position: 1; color: Theme.classic ? "#191318" : Theme.card }
    }
    GridLines { anchors.fill: parent; pitch: 32; ink: Qt.rgba(0.92, 0.84, 0.85, 0.035) }

    Item {
        anchors { left: parent.left; leftMargin: 24; top: parent.top; topMargin: head.compact ? 10 : 16; bottom: parent.bottom; bottomMargin: head.compact ? 10 : 16; right: stamp.left; rightMargin: 32 }
        Meta {
            text: "BLACK ARCHIVE  /  IDENTITY"
            font.pixelSize: 11; font.letterSpacing: 2.6
            color: Theme.classic ? "#d497ac" : Theme.rose
        }
        Label {
            text: "KUON"
            anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: -6 }
            font.pixelSize: head.compact ? 34 : 48
            font.weight: Font.ExtraBold
            font.letterSpacing: 1.1
            color: Theme.ivory
            style: Text.Raised
            styleColor: Theme.shadow
        }
        Rectangle {
            width: parent.width; height: 1
            anchors { bottom: parent.bottom; bottomMargin: head.compact ? 21 : 25 }
            color: Theme.line
        }
        Label {
            anchors.bottom: parent.bottom
            width: parent.width - info.width - 12
            color: Theme.text
            text: SystemInfo.machine.user || ""
            font.pixelSize: 13
        }
        Meta {
            id: info
            anchors { bottom: parent.bottom; right: parent.right }
            text: (Prefs.preview ? Prefs.tr("Предпросмотр", "Preview") : "Niri") + "   /   v" + Prefs.version
            font.pixelSize: 11
        }
    }
    Item {
        id: stamp
        width: head.height - (head.compact ? 30 : 40)
        height: width
        anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: -3; right: parent.right; rightMargin: 32 }
        rotation: 2
        // Direct rendering keeps the raised stamp intact at fractional scale.
        Rectangle {
            x: 7; y: 7; width: parent.width; height: parent.height
            color: Theme.bg; border.color: Theme.classic ? "#674052" : Theme.dim; radius: 2
            antialiasing: true
        }
        Rectangle {
            anchors.fill: parent
            color: Theme.ivory
            border.color: Theme.classic ? "#9d6c7f" : Theme.tint; radius: 2
            antialiasing: true
            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                color: Theme.raised
                border.color: Theme.classic ? "#8d6273" : Theme.dim
                antialiasing: true
                Image {
                    anchors.centerIn: parent
                    source: "../assets/mark.svg"
                    width: parent.width * 0.72; height: width
                    sourceSize: Qt.size(128, 128)
                    smooth: true
                }
            }
        }
    }
}
