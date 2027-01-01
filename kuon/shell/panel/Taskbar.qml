pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"
import "../theme"
import "../services"

// QS creates its platform-specific PanelWindow at runtime. The shipped
// tooling metadata describes the abstract interface.
PanelWindow { // qmllint disable uncreatable-type
    id: root
    required property string outputName
    readonly property var spaces: Niri.panelSpaces(outputName, Prefs.desktop.occupiedOnly)
    readonly property var current: spaces.find(s => s.is_active)
    readonly property var tasks: Niri.onWorkspace(current?.id)
    readonly property bool compact: width < 1100

    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.panelHeight
    exclusiveZone: Theme.panelHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: quick.shown || context.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "kuon-panel"
    color: "transparent"

    Rectangle {
        opacity: Theme.barAlpha
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.bg }
            GradientStop { position: 0.58; color: Theme.classic ? "#1e1520" : Theme.blend(Theme.layer, Theme.rose, .07) }
            GradientStop { position: 1; color: Theme.classic ? "#131015" : Theme.layer }
        }
    }
    Rectangle { width: parent.width; height: Theme.stroke; color: Prefs.desktop.panelAccent ? Theme.rose : Theme.classic ? "#593344" : Theme.line }

    // Behind task buttons and plugins. Leave primary, middle and wheel events alone.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: mouse => context.showAt(mouse.x, mouse.y)
    }
    ContextMenu { id: context; host: root; taskbar: true }

    Hit {
        id: start
        x: 5
        width: root.compact ? Theme.buttonHeight + 10 : 85 + Theme.panelIcon * 2
        height: Theme.buttonHeight
        idle: Theme.layer
        border.color: hovered || selected ? Theme.tint : Theme.edge
        topRightRadius: 11
        anchors.verticalCenter: parent.verticalCenter
        selected: Ui.view === "start" && Ui.output === root.outputName
        description: Prefs.tr("Пуск", "Start")
        onClicked: Ui.toggle("start", root.outputName)
        Image {
            x: root.compact ? (parent.width - width) / 2 : 10
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.panelIcon + 7; height: width
            source: "../assets/mark.svg"
            sourceSize: Qt.size(2 * width, 2 * height)
            rotation: start.selected ? -11 : start.hovered ? 7 : 0
            scale: start.selected ? 1.13 : 1
            Behavior on rotation { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
        }
        Label {
            visible: !root.compact
            x: 25 + Theme.panelIcon; anchors.verticalCenter: parent.verticalCenter
            text: "KUON"; font.pixelSize: Math.min(19, Theme.panelIcon - 2); font.weight: Font.ExtraBold
            font.letterSpacing: 1.8
            color: start.selected || start.hovered ? Theme.rose : Theme.ivory
        }
    }
    Rectangle {
        x: start.x + start.width + 6; width: 1; height: 20
        color: Theme.line; anchors.verticalCenter: parent.verticalCenter
    }
    // Two cached tints of one SVG, shared by every button on this output.
    FileView {
        id: sakura
        path: Prefs.base + "/shell/assets/sakura.svg"
        blockLoading: true
        function tinted(ink: color): string {
            return "data:image/svg+xml," + encodeURIComponent(text().replace("currentColor", ink.toString()));
        }
        readonly property string activeIcon: tinted(Theme.rose)
        readonly property string idleIcon: tinted(Theme.muted)
    }
    ListView {
        id: workspaces
        property Item mark: null
        x: start.x + start.width + 17
        anchors.verticalCenter: parent.verticalCenter
        readonly property int pitch: root.compact ? 32 : Theme.panelIcon + 19
        width: Math.max(0, Math.min(root.spaces.length, Math.floor(root.width * 0.34 / pitch)) * pitch - spacing)
        height: Theme.buttonHeight; spacing: 4
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: root.spaces
        currentIndex: root.spaces.findIndex(s => s.is_active)
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Hit {
            id: ws
            required property var modelData
            width: workspaces.pitch - workspaces.spacing
            height: workspaces.height
            selected: modelData.is_active
            description: Prefs.tr("Рабочий стол ", "Workspace ") + modelData.idx
            onHoveredChanged: {
                if (hovered) workspaces.mark = ws;
                else if (workspaces.mark === ws) workspaces.mark = null;
            }
            onClicked: {
                Ui.close();
                Niri.action("FocusWorkspace", {reference: {Id: modelData.id}});
            }
            Image {
                anchors { centerIn: parent; verticalCenterOffset: -1 }
                width: Theme.panelIcon + (root.compact ? 1 : 3)
                height: width
                rotation: ws.selected ? 18 : ws.hovered ? -16 : 0
                scale: ws.selected ? 1.05 : ws.hovered ? 1 : 0.82
                Behavior on rotation { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                // Supersample the petal cuts at fractional scales.
                sourceSize: Qt.size(2 * width, 2 * height)
                source: ws.selected ? sakura.activeIcon : sakura.idleIcon
            }
            Rectangle {
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                height: 2; width: ws.selected ? 18 : 5
                Behavior on width { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                color: ws.selected || ws.modelData.is_urgent ? Theme.rose : Theme.dim
                visible: ws.selected || Niri.onWorkspace(ws.modelData.id).length > 0
            }
        }
    }
    // A single tooltip serves the tray and workspace buttons.
    PopupWindow {
        id: hint
        readonly property var placement: anchor
        readonly property var mark: Ui.view ? null : workspaces.mark || statusRow.mark
        property bool shown: false
        visible: shown && !!mark
        grabFocus: false
        color: "transparent"
        implicitWidth: title.implicitWidth + 24
        implicitHeight: 32
        onMarkChanged: {
            shown = false;
            if (mark) delay.restart();
            else delay.stop();
        }
        Component.onCompleted: {
            placement.window = root;
            placement.rect.x = Qt.binding(() => mark ?
                Math.round(Math.min(root.width - implicitWidth / 2 - 4,
                    Math.max(implicitWidth / 2 + 4, mark.mapToItem(null, mark.width / 2, 0).x))) : 0);
            placement.rect.y = -6;
            placement.edges = Edges.Top;
            placement.gravity = Edges.Top;
        }
        Timer { id: delay; interval: 380; onTriggered: hint.shown = true }
        Rectangle {
            anchors.fill: parent
            color: Theme.card; border.color: Theme.line; radius: 3; topRightRadius: 8
            Meta {
                id: title
                anchors.centerIn: parent
                text: hint.mark?.description || ""
                color: Theme.ivory
            }
        }
    }
    // Keep a task target and both margins even on a compact output.
    readonly property int pluginLimit: Math.max(0, Math.floor(
        (statusRow.x - workspaces.x - workspaces.width - 66) / Math.max(1, Extensions.left.length + Extensions.right.length)))
    PluginStrip {
        id: leftStrip
        anchors { left: workspaces.right; leftMargin: 5; verticalCenter: parent.verticalCenter }
        outputName: root.outputName; ids: Extensions.left
        compact: root.compact; limit: root.pluginLimit
    }
    PluginStrip {
        id: rightStrip
        anchors { right: statusRow.left; rightMargin: 5; verticalCenter: parent.verticalCenter }
        outputName: root.outputName; ids: Extensions.right
        compact: root.compact; limit: root.pluginLimit
    }
    Meta {
        id: notice
        anchors { left: leftStrip.right; leftMargin: 7; right: rightStrip.left; rightMargin: 7; verticalCenter: parent.verticalCenter }
        text: !Niri.ready ? Prefs.tr("Нет IPC", "No IPC") : Niri.error || Apps.error
        color: Theme.rose
    }
    ListView {
        id: taskList
        visible: !notice.text
        anchors { left: leftStrip.right; leftMargin: 7; right: rightStrip.left; rightMargin: 11; verticalCenter: parent.verticalCenter }
        height: Theme.buttonHeight; spacing: 4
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
            width: !Prefs.desktop.labels ? 38 : Math.max(34, Math.min(166, Math.floor((taskList.width + 4) / Math.max(1, taskList.count)) - 4))
            height: taskList.height
            selected: modelData.is_focused
            description: modelData.title || app?.name || modelData.app_id || ""
            onClicked: {
                Ui.close();
                Niri.action("FocusWindow", {id: modelData.id});
            }
            AppIcon {
                anchors.verticalCenter: parent.verticalCenter
                x: task.width < 80 ? (parent.width - size) / 2 : 8
                size: Theme.panelIcon
                icon: task.app?.icon || ""
            }
            Label {
                x: Theme.panelIcon + 16; width: Math.max(0, parent.width - x - 6)
                visible: parent.width >= 80
                anchors.verticalCenter: parent.verticalCenter
                text: task.description
                font.pixelSize: Theme.panelHeight >= 50 ? 14 : 13
                color: task.selected ? Theme.text : Theme.muted
            }
            Rectangle {
                anchors.bottom: parent.bottom
                height: 2; width: task.selected ? parent.width - 8 : 0
                anchors.horizontalCenter: parent.horizontalCenter
                Behavior on width { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                color: Theme.tint
            }
        }
    }

    // Watch clicks on the parent bar, even over the list's empty stretch.
    Item {
        anchors.fill: parent
        TapHandler {
            enabled: Ui.contextMenu
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onPressedChanged: if (pressed) Ui.close()
        }
    }
    QuickPanel { id: quick; host: root; outputName: root.outputName }
    Status { id: statusRow; outputName: root.outputName; compact: root.compact }
}
