import QtQuick
import "../components"
import "../theme"
import "../services"

Card {
    id: player
    readonly property var source: Media.player
    readonly property bool showArt: !!source?.trackArtUrl?.startsWith("file://")
    readonly property bool hasCommands: !!source?.canControl &&
        (source.canTogglePlaying || source.canGoPrevious || source.canGoNext)

    height: 76
    accent: Theme.tint
    topRightRadius: 14
    border.color: "#46333f"
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#251922" }
        GradientStop { position: 1; color: "#151216" }
    }
    GridLines { anchors.fill: parent; pitch: 32 }

    Rectangle {
        id: cover
        x: 14; width: 48; height: 48; radius: 2
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.layer; border.color: Theme.line
        Image {
            id: artwork
            anchors.fill: parent
            anchors.margins: 2
            asynchronous: true
            source: player.showArt ? player.source.trackArtUrl : ""
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectCrop
            clip: true
        }
        Icon {
            visible: artwork.status !== Image.Ready
            anchors.centerIn: parent
            name: player.source?.isPlaying ? "wave" : "music"
            size: 26; ink: Theme.rose
        }
    }
    Column {
        anchors { left: cover.right; leftMargin: 12; right: controls.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        spacing: 3
        Label {
            width: parent.width
            text: Media.track || Prefs.tr("Нет активного плеера", "No active player")
            font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.ivory
        }
        Meta {
            width: parent.width
            text: player.source ? (Media.artist !== Media.track ? Media.artist
                : player.source.isPlaying ? Prefs.tr("Воспроизведение", "Playing") : Prefs.tr("Пауза", "Paused"))
                : Prefs.tr("Включите музыку или видео", "Play music or video")
        }
    }
    Row {
        id: controls
        visible: player.hasCommands
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 4
        Action {
            visible: !!player.source?.canGoPrevious
            icon: "prev"; iconSize: 17
            description: Prefs.tr("Предыдущий", "Previous")
            onClicked: Media.previous()
        }
        Action {
            visible: !!player.source?.canTogglePlaying
            icon: player.source?.isPlaying ? "pause" : "play"
            description: player.source?.isPlaying ? Prefs.tr("Пауза", "Pause") : Prefs.tr("Воспроизвести", "Play")
            width: 36
            idle: "#683449"; hoverColor: "#89435f"
            border.color: "#a75e79"; ink: "#fff1f4"
            onClicked: Media.play()
        }
        Action {
            visible: !!player.source?.canGoNext
            icon: "next"; iconSize: 17
            description: Prefs.tr("Следующий", "Next")
            onClicked: Media.next()
        }
    }
}
