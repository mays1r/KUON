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
    readonly property bool compact: width < 1100 || Prefs.compactPanel

    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.panelHeight
    exclusiveZone: Theme.panelHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: quick.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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
    Rectangle { width: parent.width; height: 1; color: Prefs.desktop.panelAccent ? Theme.rose : "#593344" }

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
    // Two cached tints of one SVG, shared by every button on this output.
    FileView {
        id: eclipse
        path: Prefs.base + "/shell/assets/eclipse.svg"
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
        readonly property int pitch: root.compact ? 30 : 34
        width: Math.max(0, Math.min(root.spaces.length, Math.floor(root.width * 0.34 / pitch)) * pitch - spacing)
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
            width: workspaces.pitch - workspaces.spacing
            height: 30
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
                width: root.compact ? 18 : 20
                height: width
                // Extra samples keep the corona sharp at fractional output scales.
                sourceSize: Qt.size(2 * width, 2 * height)
                source: ws.selected ? eclipse.activeIcon : eclipse.idleIcon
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
    // One passive label for the strip, independent of the number of workspaces.
    PopupWindow {
        id: hint
        readonly property var placement: anchor
        readonly property var mark: Ui.view ? null : workspaces.mark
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
            placement.rect.x = Qt.binding(() => Math.round(workspaces.x - workspaces.contentX
                + (mark ? mark.x + mark.width / 2 : 0)));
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
        (statusRow.x - workspaces.x - workspaces.width - 66) / Math.max(1, Extensions.activeIds.length)))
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
            width: !Prefs.desktop.labels ? 38 : Math.max(34, Math.min(166, Math.floor((taskList.width + 4) / Math.max(1, taskList.count)) - 4))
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
                height: 2; width: task.selected ? parent.width - 8 : 0
                anchors.horizontalCenter: parent.horizontalCenter
                Behavior on width { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                color: Theme.tint
            }
        }
    }

    QuickPanel { id: quick; host: root; outputName: root.outputName }
    Status { id: statusRow; outputName: root.outputName; compact: root.compact }
}
