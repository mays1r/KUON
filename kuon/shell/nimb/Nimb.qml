import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../theme"
import "../services"

// QS creates its platform-specific PanelWindow at runtime. The shipped
// tooling metadata describes the abstract interface.
PanelWindow { // qmllint disable uncreatable-type
    id: island
    required property string outputName
    required property int outputWidth
    readonly property bool open: Ui.view === "nimb" && Ui.output === outputName
    readonly property int handleHeight: Theme.nimbHeight
    readonly property int cardHeight: SystemInfo.light ? 216 : 174
    property real phase: 0
    // Ease the same timeline in both directions. Keeping a linear component
    // gives immediate feedback, including near the ends of a reversal.
    readonly property real progress: phase * (0.75 + 0.25 * phase * (3 - 2 * phase))

    anchors.top: true
    // Niri already leaves 12 pixels around tiled windows. Reserve just enough
    // for the handle and the two-pixel focus ring, even when expanded.
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 16
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "kuon-nimb"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    implicitWidth: Math.min(420, Math.max(1, outputWidth - 24))
    implicitHeight: handleHeight + cardHeight
    mask: Region {
        item: handle
        bottomLeftRadius: handle.bottomLeftRadius
        bottomRightRadius: handle.bottomRightRadius
        Region {
            y: island.handleHeight
            width: island.width
            height: island.phase > 0 ? island.cardHeight : 0
            bottomRightRadius: 12
            bottomLeftRadius: 3
        }
    }

    NumberAnimation {
        id: motion
        target: island
        property: "phase"
    }
    function transition() {
        motion.stop();
        const end = open ? 1 : 0;
        if (!Prefs.motion || phase === end) {
            phase = end;
            return;
        }
        motion.to = end;
        motion.duration = Math.max(1, Math.round(Prefs.duration * Math.abs(end - phase)));
        motion.start();
    }
    onOpenChanged: {
        transition();
        if (open) {
            SystemInfo.readBrightness();
            body.forceActiveFocus();
        }
    }
    Connections {
        target: Prefs
        function onMotionChanged() { island.transition(); }
    }

    Item {
        id: body
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Ui.close()
        Keys.onSpacePressed: Media.play()
        Keys.onLeftPressed: Media.setVolume(Media.volume - 5)
        Keys.onRightPressed: Media.setVolume(Media.volume + 5)

        Rectangle {
            id: handle
            width: Math.min(parent.width, island.outputWidth < 1100 ? 158 : 190)
            height: island.handleHeight
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.layer
            border.color: "#85445a"
            bottomLeftRadius: 3
            bottomRightRadius: 12
            Icon {
                x: 12; size: 16; anchors.verticalCenter: parent.verticalCenter
                name: Media.player ? "wave" : Media.audio ? (Media.muted ? "mute" : "sound") : "music"
                ink: Theme.rose
            }
            Meta {
                x: 37; width: parent.width - 66
                anchors.verticalCenter: parent.verticalCenter
                text: Media.track || (Media.audio
                    ? Media.muted ? Prefs.tr("Без звука", "Muted") : Prefs.tr("Звук  ", "Audio  ") + Media.volume + "%"
                    : Prefs.tr("Нет медиа", "No media"))
                color: Media.player || Media.audio ? Theme.text : Theme.muted
            }
            Icon {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                name: "chevron"; ink: Theme.rose; size: 14
                rotation: 180 * (1 - island.progress)
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: Ui.hover(island.outputName, true, true)
                onExited: Ui.hover(island.outputName, true, false)
                onClicked: {
                    Ui.blockHover = false;
                    Ui.hover(island.outputName, true, true);
                }
            }
        }

        Frame {
            y: island.handleHeight
            width: parent.width
            height: island.cardHeight
            visible: island.phase > 0
            opacity: island.progress
            border.color: "#603547"
            HoverHandler {
                onHoveredChanged: Ui.hover(island.outputName, false, hovered)
            }
            Item {
                width: parent.width
                height: parent.height
                enabled: island.open
                y: -6 * (1 - island.progress)
                Meta {
                    x: 16; y: 10
                    text: Prefs.tr("НИМБ", "NIMB")
                    font.letterSpacing: 2.8; font.weight: Font.Bold; color: Theme.rose
                }
                Meta {
                    anchors { right: parent.right; rightMargin: 16; top: parent.top; topMargin: 10 }
                    text: Media.player ? Media.player.identity : "KUON"
                    width: parent.width - 120
                    horizontalAlignment: Text.AlignRight
                    font.letterSpacing: 0.8
                }

                Player { id: card; x: 12; y: 36; width: parent.width - 24 }

                Row {
                    id: sound
                    anchors { top: card.bottom; topMargin: 12; left: card.left; right: card.right }
                    spacing: 10
                    Action {
                        width: 36; height: 34
                        icon: Media.muted || !Media.audio ? "mute" : "sound"
                        description: Prefs.tr("Звук", "Audio")
                        ink: Media.muted ? Theme.rose : Theme.text
                        enabled: !!Media.audio
                        onClicked: Media.mute()
                    }
                    Fader {
                        visible: !!Media.audio
                        width: parent.width - 46
                        label: Prefs.tr("Громкость", "Volume")
                        value: Media.volume
                        onAdjusted: pct => Media.setVolume(pct)
                    }
                    Label {
                        visible: !Media.audio
                        height: 34; width: parent.width - 46
                        text: Prefs.tr("Аудиовыход недоступен", "Audio output unavailable")
                        color: Theme.muted; font.pixelSize: 13
                    }
                }
                Row {
                    visible: !!SystemInfo.light
                    anchors { top: sound.bottom; topMargin: 8; left: card.left; right: card.right }
                    spacing: 10
                    Item {
                        width: 36; height: 34
                        Icon { anchors.centerIn: parent; name: "sun"; ink: Theme.ivory }
                    }
                    Fader {
                        width: parent.width - 46
                        label: Prefs.tr("Яркость", "Brightness")
                        value: SystemInfo.light?.value ?? 0
                        minimum: 1
                        live: false
                        onAdjusted: pct => SystemInfo.setBrightness(pct)
                    }
                }
            }
        }
    }
}
