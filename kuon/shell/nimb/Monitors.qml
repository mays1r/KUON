pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

Row {
    id: tiles
    spacing: 8
    height: 68
    Repeater {
        model: Extensions.nimb.length
        Hit {
            id: slot
            required property int index
            readonly property string key: Extensions.nimb[index] || ""
            readonly property var runtime: Extensions.live[key]
            width: Math.floor((tiles.width + tiles.spacing) / Math.max(1, Extensions.nimb.length)) - tiles.spacing
            height: tiles.height
            idle: Theme.card
            topRightRadius: 11
            border.color: activeFocus || hovered ? Theme.rose : Theme.line
            description: slot.runtime?.description || ""
            onClicked: Ui.nimbDetail = key
            Loader {
                anchors.fill: parent
                sourceComponent: slot.runtime?.island ?? null
            }
        }
    }
}
