pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../theme"

Column {
    id: row
    property string title: ""
    property bool dense: false
    property string option: ""
    required property var values
    property var labels: values
    property var current: Prefs.desktop[option]
    signal picked(var value)
    function choose(index) {
        if (current === values[index]) return;
        if (option) Personal.request(option, values[index]);
        else picked(values[index]);
    }
    spacing: dense ? 4 : 7
    width: parent.width

    Note {
        visible: !!text; text: row.title
        color: Theme.text; font.pixelSize: 14
    }
    Flow {
        width: parent.width
        spacing: 5
        Repeater {
            id: options
            model: row.values.length
            Action {
                id: choice
                required property int index
                width: Math.min(row.width, Math.max(52, implicitWidth + 5))
                inset: row.dense ? 6 : 10
                label: String(row.labels[index] ?? "")
                selected: row.values[index] === row.current
                idle: Theme.raised
                border.color: activeFocus ? Theme.rose : selected ? Theme.tint : Theme.edge
                ink: selected ? Theme.glow : Theme.text
                onClicked: row.choose(index)
                function step(delta) {
                    const n = (index + delta + options.count) % options.count;
                    options.itemAt(n)?.forceActiveFocus();
                    row.choose(n);
                }
                Keys.onLeftPressed: step(-1)
                Keys.onRightPressed: step(1)
                Rectangle {
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                    width: parent.width - 16; height: 2; color: Theme.rose
                    visible: choice.selected
                }
            }
        }
    }
}
