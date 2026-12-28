import QtQuick
import "../theme"

Rectangle {
    id: bar
    required property Flickable view
    width: 3
    radius: 1
    color: Theme.edge
    visible: view.contentHeight > view.height
    Rectangle {
        width: parent.width
        height: Math.min(parent.height, Math.max(16, bar.view.visibleArea.heightRatio * parent.height))
        y: Math.min(parent.height - height, Math.max(0, bar.view.visibleArea.yPosition * parent.height))
        radius: 1
        color: Theme.dim
    }
}
