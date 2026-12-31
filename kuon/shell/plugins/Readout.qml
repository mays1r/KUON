pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../theme"

// Both monitors reserve a constant span. Changing values never move a task.
Item {
    id: readout
    required property string firstLabel
    required property string firstValue
    required property string secondLabel
    required property string secondValue
    property real firstSpan: width / 2
    readonly property bool narrow: width < 130

    component Value: Item {
        id: cell
        required property string caption
        required property string amount
        required property color ink
        required property real span
        width: readout.narrow ? readout.width : span
        height: readout.narrow ? 15 : 32
        Row {
            spacing: 4
            anchors.centerIn: parent
            Label {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: cell.caption.length === 1 ? 14 : 10
                font.weight: Font.DemiBold
                color: cell.ink
                text: cell.caption
            }
            Meta {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.ivory
                text: cell.amount
                font.pixelSize: readout.narrow ? 11 : 12
                font.weight: Font.Medium
            }
        }
    }
    Grid {
        anchors.centerIn: parent
        columns: readout.narrow ? 1 : 2
        Value { span: readout.firstSpan; caption: readout.firstLabel; amount: readout.firstValue; ink: Theme.rose }
        Value { span: readout.width - readout.firstSpan; caption: readout.secondLabel; amount: readout.secondValue; ink: Theme.muted }
    }
}
