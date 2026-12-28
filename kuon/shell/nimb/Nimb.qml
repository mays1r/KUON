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
    readonly property bool open: Ui.view === "nimb" && Ui.output === outputName
    property real progress: open ? 1 : 0

    anchors.bottom: true
    // The input surface includes the narrow visual gap above the taskbar.
    margins.bottom: Theme.panelHeight // qmllint disable missing-property
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kuon-nimb"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    implicitWidth: 420
    implicitHeight: SystemInfo.light ? 224 : 182
    visible: open || progress > 0
    Behavior on progress {
        NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic }
    }
    onOpenChanged: if (open) {
        SystemInfo.readBrightness();
        body.forceActiveFocus();
    }

    Item {
        id: body
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Ui.close()
        Keys.onSpacePressed: Media.play()
        Keys.onLeftPressed: Media.setVolume(Media.volume - 5)
        Keys.onRightPressed: Media.setVolume(Media.volume + 5)
        HoverHandler {
            id: hover
            onHoveredChanged: Ui.hover(island.outputName, false, hovered)
        }

        Frame {
            width: parent.width
            height: parent.height - 8
            y: (1 - island.progress) * 15
            opacity: island.progress
            transformOrigin: Item.Bottom
            scale: 0.965 + 0.035 * island.progress
            enabled: island.open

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
