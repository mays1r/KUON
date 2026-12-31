pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import "../components"
import "../theme"
import "../services"
import "CatMotion.js" as Motion

Plugin {
    id: cat
    api: 1
    pluginId: "cat"
    feeds: ["system"]
    normalWidth: options.caption ? 136 : 68
    compactWidth: 42
    readonly property var cpu: samples?.system?.cpu?.percent
    // One compositor notification per session, with no input device access.
    // Keep sampling, but let the panel rest when nobody is interacting.
    readonly property IdleMonitor idle: IdleMonitor {
        enabled: Prefs.motion
        timeout: 30
        respectInhibitors: false
    }
    readonly property bool moving: Prefs.motion && !idle.isIdle && !WinKey.fullscreen
    property int stage: -1
    onCpuChanged: stage = Motion.stage(cpu, stage)
    readonly property string activity: ["sleep", "walk", "run", "jump"][stage] || "waiting"
    readonly property string name: Prefs.tr("котик.exe", "kitty.exe")
    readonly property string reading: stage < 0 ? "—" : cpu + "%"
    readonly property string verb: stage < 0 ? Prefs.tr("Жду замер", "Sampling")
        : Prefs.ru ? ["Спит", "Гуляет", "Бежит", "Прыгает"][stage]
                   : ["Sleeping", "Walking", "Running", "Jumping"][stage]
    description: name + " · " + verb + " · CPU " + reading

    widget: Component {
        Item {
            id: tile
            Row {
                anchors.centerIn: parent
                spacing: 5
                CatSprite {
                    height: Math.min(36, tile.height - 2, Math.floor((tile.width - 4) * 26 / 36))
                    stage: cat.stage
                    animate: cat.moving && Ui.plugin !== cat.pluginId
                }
                Meta {
                    visible: cat.options.caption && tile.width >= 128
                    anchors.verticalCenter: parent.verticalCenter
                    text: cat.name
                    color: Ui.plugin === cat.pluginId ? Theme.rose : Theme.ivory
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
        }
    }
    details: Component {
        Column {
            id: page
            spacing: 14
            Card {
                width: page.width; height: 132
                accent: Theme.rose
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.selected }
                    GradientStop { position: 1; color: Theme.layer }
                }
                GridLines { anchors.fill: parent; pitch: 24 }
                Meta {
                    x: 17; y: 15
                    color: Theme.rose; font.letterSpacing: 1
                    text: cat.name
                }
                Row {
                    x: 16; y: 33; spacing: 8
                    Label {
                        id: measure
                        text: cat.reading; font.pixelSize: page.width < 300 ? 33 : 39
                        font.weight: Font.Bold; color: Theme.ivory
                    }
                    Meta {
                        text: "CPU"; anchors.baseline: measure.baseline
                        color: Theme.rose; font.pixelSize: 13
                    }
                }
                Label {
                    x: 17; y: 91; text: cat.verb
                    color: Theme.muted; font.pixelSize: 14
                }
                CatSprite {
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    height: page.width < 300 ? 68 : 86
                    animate: cat.moving
                    stage: cat.stage
                }
            }
            Row {
                width: page.width; spacing: 4
                Repeater {
                    model: 4
                    Column {
                        id: item
                        required property int index
                        readonly property bool current: cat.stage === index
                        width: Math.floor((page.width - 12) / 4); spacing: 6
                        Rectangle {
                            width: parent.width; height: 4
                            color: item.current ? Theme.rose : Theme.line
                            Behavior on color { ColorAnimation { duration: Prefs.fast } }
                        }
                        Label {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter
                            text: Prefs.ru ? ["Сон", "Шаг", "Бег", "Прыжок"][item.index]
                                           : ["Sleep", "Walk", "Run", "Jump"][item.index]
                            font.pixelSize: 12
                            color: item.current ? Theme.ivory : Theme.muted
                        }
                    }
                }
            }
        }
    }
}
