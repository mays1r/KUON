import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: paper
    required property string choice
    property bool small: false
    readonly property bool classic: choice === "higan" || choice === "grid"
    readonly property bool photograph: ["mist", "city", "ridge"].includes(choice)
    color: "#0d090e"
    clip: true

    Image {
        anchors.fill: parent
        asynchronous: true
        autoTransform: true
        retainWhileLoading: true
        sourceSize: paper.small ? Qt.size(360, 220)
            : Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
        source: paper.photograph ? "../assets/" + paper.choice + ".jpg"
              : paper.choice === "custom" ? Prefs.customImage : ""
        fillMode: Prefs.desktop.fit === "contain" ? Image.PreserveAspectFit
                  : Prefs.desktop.fit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop
        opacity: paper.choice === "mist" ? 0.70 : 1
    }
    // A quiet tint at the panel edges for the bundled photographs.
    // Local pictures keep their own colours.
    Rectangle {
        visible: paper.photograph
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#72100c14" }
            GradientStop { position: 0.44; color: "#40231320" }
            GradientStop { position: 1; color: "#26150610" }
        }
    }
    Rectangle {
        visible: paper.photograph
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#77120d16" }
            GradientStop { position: 0.34; color: "#160d0b10" }
            GradientStop { position: 0.70; color: "#0d14090e" }
            GradientStop { position: 1; color: "#a30b080e" }
        }
    }
    Image {
        anchors.fill: parent
        visible: paper.classic
        source: visible ? "../assets/paper.svg" : ""
        sourceSize: Qt.size(width, height)
        fillMode: Image.Stretch
    }
    GridLines { anchors.fill: parent; visible: paper.classic; pitch: paper.small ? 14 : 64 }

    Item {
        id: plate
        width: Math.min(parent.width * 0.485, parent.height * 0.81)
        height: width
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -Theme.panelHeight * 0.25
        x: parent.width * 0.715 - width / 2
        visible: paper.choice === "higan"

        Image {
            anchors.fill: parent
            source: plate.visible ? "../assets/higan.png" : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            mipmap: true
            opacity: 0.86
        }
        Column {
            visible: !paper.small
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
        visible: paper.choice === "grid"
        spacing: 16
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: "../assets/mark.svg"
            sourceSize: paper.small ? Qt.size(28, 28) : Qt.size(92, 92)
            opacity: 0.8
        }
        Meta {
            visible: !paper.small
            text: Theme.hasKanji ? "KUON  /  久遠" : "KUON"
            font.letterSpacing: 4
            color: Theme.rose
        }
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: (Prefs.desktop.wallpaperDim || 0) / 100
        visible: opacity > 0
    }
}
