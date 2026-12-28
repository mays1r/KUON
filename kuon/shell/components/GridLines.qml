pragma ComponentBehavior: Bound

import QtQuick
import "../theme"

Item {
    id: grid
    property int pitch: 64
    property color ink: Theme.grid

    Repeater {
        model: Math.max(0, Math.floor(grid.width / grid.pitch))
        Rectangle {
            required property int index
            x: (index + 1) * grid.pitch - 1
            width: 1
            height: grid.height
            color: grid.ink
        }
    }
    Repeater {
        model: Math.max(0, Math.floor(grid.height / grid.pitch))
        Rectangle {
            required property int index
            y: (index + 1) * grid.pitch - 1
            height: 1
            width: grid.width
            color: grid.ink
        }
    }
}
