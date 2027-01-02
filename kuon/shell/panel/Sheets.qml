pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../start"
import "../search"
import "../clipboard"
import "../settings"

// QS creates its platform-specific PanelWindow at runtime. The shipped
// tooling metadata describes the abstract interface.
PanelWindow { // qmllint disable uncreatable-type
    id: overlay
    required property string outputName
    readonly property bool open: Ui.output === outputName && ["start", "search", "settings", "keys", "clipboard"].includes(Ui.view)
    property string page: ""
    property bool catalogOpen: false
    property real progress: open ? 1 : 0

    anchors { left: true; right: true; top: true; bottom: true }
    margins.bottom: Theme.panelHeight // qmllint disable missing-property
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kuon-sheets"
    WlrLayershell.keyboardFocus: open && !Ui.winHelp && !Ui.wallPreview ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: open || progress > 0
    mask: open && !Ui.winHelp && !Ui.wallPreview ? null : emptyMask
    Region { id: emptyMask; width: 0; height: 0 }
    Behavior on progress {
        NumberAnimation {
            duration: Prefs.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.24, 0.19, 0.32, 1, 1, 1]
        }
    }

    Connections {
        target: Ui
        function onClosed() { search.releaseFocus(); }
        function onOpened(name) {
            if (Ui.output !== overlay.outputName || name === "nimb")
                return;
            overlay.page = name;
            if (name === "start") {
                overlay.catalogOpen = Prefs.desktop.listStart;
                if (Prefs.compactStart && !overlay.catalogOpen) quickStart.reset();
                else if (Prefs.compactStart) (compactMenu.item as Compact)?.reset();
                else (start.item as Start)?.reset();
            }
            if (name === "search") search.reset();
            if (name === "settings") {
                settings.active = true;
                (settings.item as Settings)?.reset();
            }
            if (name === "keys") (keys.item as Shortcuts)?.reset();
        }
    }

    Item {
        id: sheetArea
        // A hidden layer surface reports zero size before its first configure.
        // Keep list geometry stable across maps, output changes and DPI changes.
        readonly property real zoom: Math.max(1, Math.min(Prefs.zoom, (parent.width || 1024) / 790, (parent.height || 640) / 383))
        transformOrigin: Item.TopLeft
        scale: zoom
        width: Math.floor((parent.width || 1024) / zoom)
        height: Math.floor((parent.height || 640) / zoom)
        readonly property int safeTop: Theme.nimbHeight + 6
        readonly property int availableHeight: height - safeTop - 12
        enabled: overlay.open
        opacity: overlay.progress
        Keys.onEscapePressed: Ui.close()
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: Ui.close()
        }

        QuickStart {
            id: quickStart
            visible: overlay.page === "start" && Prefs.compactStart && !overlay.catalogOpen
            width: Math.min(280, parent.width - 24)
            height: Math.min(438, sheetArea.availableHeight)
            x: 9
            y: parent.height - height - 9 + Math.round((1 - overlay.progress) * 16)
            onCatalog: { overlay.catalogOpen = true; (compactMenu.item as Compact)?.reset(); }
            onTypeToSearch: text => { Ui.open("search", overlay.outputName); search.seed(text); }
        }
        // Keep the quick actions ready. Large application lists and shortcut
        // rows exist only for their own view, including its closing animation.
        Loader {
            id: compactMenu
            focus: active
            sourceComponent: Compact {}
            active: (overlay.open || overlay.progress > 0) && overlay.page === "start" && Prefs.compactStart && overlay.catalogOpen
            width: Math.min(parent.width - 24, 410, Math.floor(440 / sheetArea.zoom))
            height: Math.min(548, sheetArea.availableHeight)
            x: 12
            y: parent.height - height - 12 + Math.round((1 - overlay.progress) * 24)
        }
        Loader {
            id: start
            focus: active
            sourceComponent: Start {}
            active: (overlay.open || overlay.progress > 0) && overlay.page === "start" && !Prefs.compactStart
            width: Math.min(parent.width - 24, Math.max(660, Math.min(748, Math.round(0.48 * parent.width))))
            height: Math.min(590, sheetArea.availableHeight)
            x: 12
            y: parent.height - height - 12 + Math.round((1 - overlay.progress) * 32)
        }
        // Create the navigation once on its first visit per output. Settings
        // unloads the editor on close, but an in-flight update must survive.
        Loader {
            id: settings
            active: false
            visible: overlay.page === "settings"
            focus: visible && overlay.open
            sourceComponent: Settings {
                closing: settings.visible && !overlay.open && overlay.progress > 0
            }
            width: Math.min(1160, parent.width - 32)
            height: Math.min(676, sheetArea.availableHeight)
            x: Math.round((parent.width - width) / 2)
            y: Math.max(sheetArea.safeTop, Math.round((parent.height - height) / 2)) + (1 - overlay.progress) * 16
        }
        Loader {
            id: keys
            focus: active
            sourceComponent: Shortcuts {}
            active: (overlay.open || overlay.progress > 0) && overlay.page === "keys"
            width: Math.min(656, parent.width - 24)
            height: Math.min(442, sheetArea.availableHeight)
            x: Math.round((parent.width - width) / 2)
            y: Math.max(sheetArea.safeTop, Math.round((parent.height - height) / 2)) + Math.round((1 - overlay.progress) * 16)
        }
        Loader {
            active: overlay.page === "clipboard" && (overlay.open || overlay.progress > 0)
            focus: active
            width: Math.min(508, parent.width - 24)
            height: Math.min(ClipHistory.enabled ? 468 : 284, sheetArea.availableHeight)
            x: Math.round((parent.width - width) / 2)
            y: Math.max(sheetArea.safeTop, Math.round((parent.height - height) / 2)) + Math.round((1 - overlay.progress) * 16)
            sourceComponent: History {}
        }
        Search {
            id: search
            visible: overlay.page === "search"
            width: Math.min(536, parent.width - 24)
            height: Math.min(114 + 42 * Math.min(6, Math.max(1, search.results.length)), sheetArea.availableHeight)
            x: Math.round((parent.width - width) / 2)
            y: Math.max(sheetArea.safeTop, Math.round((parent.height - 366) * 0.4)) - Math.round((1 - overlay.progress) * 26)
        }
    }
}
