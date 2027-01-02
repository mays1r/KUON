pragma ComponentBehavior: Bound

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
    readonly property bool hasCards: Extensions.nimb.length > 0
    readonly property bool inspecting: open && !!Ui.nimbDetail && Extensions.nimb.includes(Ui.nimbDetail)
    readonly property int cardHeight: (SystemInfo.light ? 232 : 190) + (hasCards ? 82 : 0)
    readonly property var monitor: Extensions.nimb.includes("system") ? Extensions.live.system : null
    property real phase: 0
    // A single reversible timeline drives both the visible frame and input mask.
    // The small linear term starts moving on the first tick, even at the ends.
    readonly property real progress: phase * (0.24 + 0.76 * phase * (3 - 2 * phase))
    readonly property int compactWidth: Math.min(width, Theme.nimbWidth - (outputWidth < 1100 ? 38 : 0))
    readonly property int span: compactWidth + Math.round((width - compactWidth) * progress)
    function revealRow(start, end) {
        return Math.min(1, Math.max(0, (progress - start) / (end - start)));
    }

    anchors.top: true
    // Niri already leaves 12 pixels around tiled windows. Reserve just enough
    // for the handle and the two-pixel focus ring, even when expanded.
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: handleHeight - 10
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "kuon-nimb"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    implicitWidth: Math.min(480, Math.max(1, outputWidth - 24))
    implicitHeight: handleHeight + cardHeight
    mask: Region {
        item: handle
        bottomLeftRadius: handle.bottomLeftRadius
        bottomRightRadius: handle.bottomRightRadius
        Region {
            item: reveal
            bottomRightRadius: Theme.corner(12)
            bottomLeftRadius: Theme.corner(3)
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
        motion.duration = Math.max(1, Math.round(Theme.islandMotion * 100 / Prefs.speed * Math.abs(end - phase)));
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
        Keys.onEscapePressed: {
            if (island.inspecting) Ui.nimbDetail = "";
            else Ui.close();
        }
        Keys.onSpacePressed: if (!island.inspecting) Media.play()
        Keys.onLeftPressed: if (!island.inspecting) Media.setVolume(Media.volume - 5)
        Keys.onRightPressed: if (!island.inspecting) Media.setVolume(Media.volume + 5)

        Rectangle {
            id: handle
            width: island.span
            height: island.handleHeight
            anchors.horizontalCenter: parent.horizontalCenter
            color: "transparent"
            border.width: Theme.stroke
            border.color: island.open ? Theme.tint : Theme.dim
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.fade(Theme.selected, Theme.nimbAlpha) }
                GradientStop { position: .4; color: Theme.fade(Theme.layer, Theme.nimbAlpha) }
                GradientStop { position: 1; color: Theme.fade(Theme.layer, Theme.nimbAlpha) }
            }
            bottomLeftRadius: Math.round(Theme.corner(3) * (1 - island.progress))
            bottomRightRadius: Math.round(Theme.corner(16) * (1 - island.progress))
            Icon {
                x: 13; size: 18; anchors.verticalCenter: parent.verticalCenter
                name: island.open || Media.player ? "wave" : island.monitor ? "cpu" : Media.audio ? (Media.muted ? "mute" : "sound") : "music"
                ink: Theme.rose
            }
            Meta {
                readonly property bool narrow: island.compactWidth < 216
                x: narrow ? 33 : 41; width: parent.width - (narrow ? 64 : 79)
                fontSizeMode: narrow && !island.open && !Media.track ? Text.HorizontalFit : Text.FixedSize
                minimumPixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 12; font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                text: island.open ? Theme.paletteName + "   /   " + Prefs.tr("НИМБ", "NIMB")
                    : Media.track || (island.monitor
                    ? (narrow ? "" : "CPU ") + island.monitor.cpuText + (narrow ? "  RAM " : "  ·  RAM ") + island.monitor.memoryText
                    : Media.audio ? Media.muted ? Prefs.tr("Без звука", "Muted")
                                               : Prefs.tr("Звук  ", "Audio  ") + Media.volume + "%"
                                  : Prefs.tr("НИМБ", "NIMB"))
                color: Theme.ivory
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
            id: reveal
            x: Math.round((parent.width - island.span) / 2)
            y: island.handleHeight
            width: island.span
            height: Math.round(island.cardHeight * island.progress)
            clip: true
            visible: height > 0
            opacity: 0.24 + 0.76 * island.progress
            border.color: Theme.classic ? "#603547" : Theme.line
            color: Theme.fade(Theme.frame, Theme.nimbAlpha)
            HoverHandler {
                onHoveredChanged: Ui.hover(island.outputName, false, hovered)
            }
            Item {
                // The layout stays at full size. Reveal it without stretching text.
                width: island.width
                height: island.cardHeight
                enabled: island.open
                x: -reveal.x
                y: Math.round(-18 * (1 - island.progress))

                Loader {
                    anchors.fill: parent
                    active: island.inspecting
                    sourceComponent: MonitorPage { outputName: island.outputName }
                }
                Item {
                    anchors.fill: parent
                    visible: !island.inspecting
                    enabled: !island.inspecting
                    Meta {
                        x: reveal.x + 16; y: 10
                        opacity: island.revealRow(0.10, 0.28)
                        text: Prefs.tr("МЕДИА", "MEDIA")
                        font.letterSpacing: 2.8; font.weight: Font.Bold; color: Theme.rose
                    }
                    Meta {
                        anchors { right: parent.right; rightMargin: reveal.x + 16; top: parent.top; topMargin: 10 }
                        text: Media.player ? Media.player.identity : "KUON"
                        opacity: island.revealRow(0.10, 0.28)
                        width: Math.max(0, reveal.width - 120)
                        horizontalAlignment: Text.AlignRight
                        font.letterSpacing: 0.8
                    }

                    Loader {
                        id: card; x: 14; y: 40; width: parent.width - 28; height: 76
                        active: island.open || island.progress > 0
                        sourceComponent: Player {}
                        opacity: island.revealRow(0.34, 0.68)
                    }

                    Row {
                        id: sound
                        opacity: island.revealRow(0.52, 0.81)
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
                        opacity: island.revealRow(0.61, 0.9)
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
                    Loader {
                        anchors { left: card.left; right: card.right; bottom: parent.bottom; bottomMargin: 14 }
                        active: island.progress > 0 && island.hasCards && !island.inspecting
                        opacity: island.revealRow(0.68, 0.98)
                        sourceComponent: Monitors {}
                    }
                }
            }
        }
    }
}
