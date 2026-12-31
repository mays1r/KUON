pragma ComponentBehavior: Bound

import QtQuick

// A single cached texture, 8 poses × 4 gaits. Only the crop moves.
Item {
    id: sprite
    required property int stage
    required property bool animate
    property int frame: 0
    readonly property int row: Math.max(0, stage)
    readonly property int rest: [0, 1, 0, 4][row]
    readonly property int pose: tick.running ? frame : rest
    implicitWidth: Math.round(height * 36 / 26)
    implicitHeight: 26
    clip: true
    onStageChanged: frame = 0
    Image {
        x: -sprite.pose * sprite.width
        y: -sprite.row * sprite.height
        width: sprite.width * 8; height: sprite.height * 4
        source: "../assets/cat.png"
        smooth: false
        mipmap: false
    }
    Timer {
        id: tick
        running: sprite.visible && sprite.animate && sprite.stage >= 0
        interval: [1350, 174, 110, 91][sprite.row]
        repeat: true
        onTriggered: sprite.frame = (sprite.frame + 1) % 8
    }
}
