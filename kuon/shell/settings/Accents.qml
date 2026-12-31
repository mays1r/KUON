pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Row {
    id: swatches
    property bool dense: false
    property int swatchHeight: 40
    spacing: 6; width: parent.width
    Repeater {
        model: ["rose", "wine", "iris"]
        Hit {
            id: option
            required property int index
            required property string modelData
            width: Math.floor((parent.width - 12) / 3); height: swatches.dense ? swatches.swatchHeight : 73
            description: Prefs.ru ? ["Пыльная роза", "Кармин", "Ирис"][index]
                                  : ["Dusty rose", "Carmine", "Iris"][index]
            selected: Prefs.desktop.accent === modelData
            idle: Theme.layer
            border.color: activeFocus ? Theme.rose : selected ? Theme.tint : Theme.edge
            onClicked: if (!selected) Personal.request("accent", modelData)
            Rectangle {
                x: swatches.dense ? 6 : 10; y: x; width: parent.width - 2 * x
                height: swatches.dense ? parent.height - 2 * y : 25
                radius: 2; topRightRadius: 8
                color: ["#b55b79", "#c35268", "#a982b8"][option.index]
                Icon {
                    visible: option.selected; name: "check"; ink: Theme.bg
                    anchors.centerIn: parent
                }
            }
            Label {
                visible: !swatches.dense
                anchors { bottom: parent.bottom; bottomMargin: 11; horizontalCenter: parent.horizontalCenter }
                font.pixelSize: 12; text: option.description
            }
        }
    }
}
