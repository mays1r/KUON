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
    id: root
    required property string outputName
    readonly property var spaces: Niri.onOutput(outputName)
    readonly property var current: spaces.find(s => s.is_active)
    readonly property var tasks: Niri.onWorkspace(current?.id)
    readonly property bool compact: width < 1100

    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.panelHeight
    exclusiveZone: Theme.panelHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "kuon-panel"
    color: Theme.bg

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.bg }
            GradientStop { position: 0.58; color: "#1e1520" }
            GradientStop { position: 1; color: "#131015" }
        }
    }
    Rectangle { width: parent.width; height: 1; color: "#593344" }

    Hit {
        id: start
        x: 6
        width: root.compact ? 44 : 112
        height: 34
        anchors.verticalCenter: parent.verticalCenter
        selected: Ui.view === "start" && Ui.output === root.outputName
        description: Prefs.tr("Пуск", "Start")
        onClicked: Ui.toggle("start", root.outputName)
        Image {
            x: 9; anchors.verticalCenter: parent.verticalCenter
            source: "../assets/mark.svg"
            sourceSize: Qt.size(26, 26)
        }
        Label {
            visible: !root.compact
            x: 43; anchors.verticalCenter: parent.verticalCenter
            text: "KUON"; font.pixelSize: 16; font.weight: Font.ExtraBold
            font.letterSpacing: 1.3
            color: start.selected || start.hovered ? Theme.rose : Theme.ivory
        }
    }
    Rectangle {
        x: start.x + start.width + 6; width: 1; height: 20
        color: Theme.line; anchors.verticalCenter: parent.verticalCenter
    }
    ListView {
        id: workspaces
        x: start.x + start.width + 17
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(Math.max(0, root.spaces.length * (root.compact ? 34 : 40) - 4), root.width * 0.16)
        height: 30; spacing: 4
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: root.spaces
        currentIndex: root.spaces.findIndex(s => s.is_active)
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Hit {
            id: ws
            required property var modelData
            width: root.compact ? 30 : 36
            height: 30
            selected: modelData.is_active
            description: Prefs.tr("Рабочий стол ", "Workspace ") + modelData.idx
            onClicked: {
                Ui.close();
                Niri.action("FocusWorkspace", {reference: {Id: modelData.id}});
            }
            Meta {
                anchors.centerIn: parent
                color: ws.selected || ws.modelData.is_urgent ? Theme.rose : Theme.muted
                text: String(ws.modelData.idx).padStart(2, "0")
                font.weight: ws.selected ? Font.Bold : Font.Normal
            }
            Rectangle {
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                height: 2; width: ws.selected ? 18 : 5
                color: ws.selected ? Theme.rose : Theme.dim
                visible: ws.selected || Niri.onWorkspace(ws.modelData.id).length > 0
            }
        }
    }
    Meta {
        id: notice
        anchors { left: workspaces.right; leftMargin: 12; right: trigger.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        text: !Niri.ready ? Prefs.tr("Нет IPC", "No IPC") : Niri.error || Apps.error
        color: Theme.rose
    }
    ListView {
        id: taskList
        visible: !notice.text
        anchors { left: workspaces.right; leftMargin: 12; right: trigger.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
        height: 32; spacing: 4
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: root.tasks
        currentIndex: root.tasks.findIndex(w => w.is_focused)
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Hit {
            id: task
            required property var modelData
            readonly property var app: Apps.forWindow(modelData.app_id)
            width: Math.max(34, Math.min(166, Math.floor((taskList.width + 4) / Math.max(1, taskList.count)) - 4))
            height: 32
            selected: modelData.is_focused
            description: modelData.title || app?.name || modelData.app_id || ""
            onClicked: {
                Ui.close();
                Niri.action("FocusWindow", {id: modelData.id});
            }
            AppIcon {
                anchors.verticalCenter: parent.verticalCenter
                x: task.width < 80 ? (parent.width - size) / 2 : 8
                size: 18
                icon: task.app?.icon || ""
            }
            Label {
                x: 34; width: Math.max(0, parent.width - 40)
                visible: parent.width >= 80
                anchors.verticalCenter: parent.verticalCenter
                text: task.description
                font.pixelSize: 12
                color: task.selected ? Theme.text : Theme.muted
            }
            Rectangle {
                anchors.bottom: parent.bottom
                height: 2; x: 4; width: parent.width - 8
                visible: task.selected
                color: Theme.tint
            }
        }
    }

    Item {
        id: trigger
        width: root.compact ? 156 : 208
        height: parent.height
        anchors.horizontalCenter: parent.horizontalCenter
        readonly property bool active: Ui.view === "nimb" && Ui.output === root.outputName
        Rectangle {
            height: 30
            width: trigger.active ? parent.width : parent.width - 14
            anchors.centerIn: parent
            color: Theme.layer; border.color: trigger.active ? Theme.rose : "#644255"
            radius: 3; topRightRadius: 12; bottomLeftRadius: 12
            Behavior on width { NumberAnimation { duration: Prefs.fast; easing.type: Easing.OutCubic } }
            Icon {
                x: 13; size: 19; anchors.verticalCenter: parent.verticalCenter
                name: Media.player ? "wave" : "music"; ink: Theme.rose
            }
            Meta {
                anchors.verticalCenter: parent.verticalCenter
                x: 42; width: parent.width - 70
                text: Media.track || Prefs.tr("Нет медиа", "No media")
                font.pixelSize: 12; color: Media.player ? Theme.text : Theme.muted
            }
            Icon {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                name: "chevron"; ink: Theme.rose; size: 14
                rotation: trigger.active ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: Prefs.fast } }
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: Ui.hover(root.outputName, true, true)
            onExited: Ui.hover(root.outputName, true, false)
            onClicked: {
                Ui.blockHover = false;
                Ui.hover(root.outputName, true, true);
                if (!trigger.active) Ui.open("nimb", root.outputName);
            }
        }
    }

    Status { outputName: root.outputName; compact: root.compact }
}
