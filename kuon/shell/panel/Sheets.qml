import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../start"
import "../search"

PanelWindow {
    id: overlay
    required property string outputName
    readonly property bool open: Ui.output === outputName && ["start", "search"].includes(Ui.view)
    property string page: ""
    property real progress: open ? 1 : 0

    anchors { left: true; right: true; top: true; bottom: true }
    margins.bottom: Theme.panelHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kuon-sheets"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: open || progress > 0
    Behavior on progress {
        NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic }
    }

    Connections {
        target: Ui
        function onClosed() { search.releaseFocus(); }
        function onOpened(name) {
            if (Ui.output !== overlay.outputName || name === "nimb")
                return;
            overlay.page = name;
            if (name === "start") start.reset();
            if (name === "search") search.reset();
        }
    }

    Item {
        id: layer
        anchors.fill: parent
        enabled: overlay.open
        opacity: overlay.progress
        Keys.onEscapePressed: Ui.close()
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: Ui.close()
        }

        Start {
            id: start
            visible: overlay.page === "start"
            width: Math.min(parent.width - 24, Math.max(660, Math.min(748, Math.round(0.48 * parent.width))))
            height: Math.min(590, parent.height - 24)
            x: 12
            y: parent.height - height - 12 + (1 - overlay.progress) * 12
        }
        Search {
            id: search
            visible: overlay.page === "search"
            width: Math.min(536, parent.width - 24)
            height: Math.min(114 + 42 * Math.min(6, Math.max(1, search.results.length)), parent.height - 32)
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - Math.min(366, parent.height - 32)) * 0.4) + (1 - overlay.progress) * 10
        }
    }
}
