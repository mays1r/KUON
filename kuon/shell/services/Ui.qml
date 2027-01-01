pragma Singleton

import QtQuick
import Quickshell
import "../theme"

Singleton {
    id: root
    property string view: ""
    property bool winHelp: false
    property bool wallPreview: false
    property string output: ""
    property string route: "home"
    property real pluginCenter: 0
    property string nimbDetail: ""
    // Keep the current UI in place until the requested frames have been taken.
    property string capturePhase: ""
    function capture() {
        if (!capturePhase) capturePhase = "freezing";
        else if (view === "capture") close();
        else capturePhase = "closing";
    }
    onViewChanged: {
        if (view !== "nimb") nimbDetail = "";
        if (view !== "capture" && capturePhase && capturePhase !== "freezing") capturePhase = "closing";
    }
    readonly property string plugin: view.startsWith("plugin:") ? view.slice(7) : ""
    readonly property bool contextMenu: view === "panel-menu" || view === "desktop-menu"
    readonly property bool popup: !!plugin || ["audio", "network", "bluetooth", "power", "calendar", "inbox"].includes(view)

    function settings(page, screenName) {
        route = page;
        open("settings", screenName || output || currentScreen);
    }
    property bool triggerInside: false
    property bool islandInside: false
    property bool dragging: false
    property bool keyboardIsland: false
    property bool blockHover: false
    readonly property bool inside: triggerInside || islandInside || dragging
    readonly property string currentScreen: Niri.focusedOutput || Quickshell.screens[0]?.name || ""
    signal cycleTabs(int delta)
    function tabDelta(event) {
        if (view !== "settings" || !(event.modifiers & Qt.ControlModifier)) return 0;
        if ([Qt.Key_Q, "Й".charCodeAt(0)].includes(event.key)) return -1;
        if ([Qt.Key_E, "У".charCodeAt(0)].includes(event.key)) return 1;
        return 0;
    }
    signal opened(string name)
    signal closed()

    // A held Win owns only its transient view. Never close a later shortcut,
    // a manually opened help sheet, or a different panel on release.
    function showWinHelp() {
        if (view !== "keys") open("keys", currentScreen, true);
    }
    function hideWinHelp() {
        if (winHelp && view === "keys") close();
    }

    function open(name, screenName, temporary) {
        winHelp = temporary === true;
        dismiss.stop();
        if (view === "nimb" && name !== "nimb") {
            triggerInside = false;
            islandInside = false;
            dragging = false;
        }
        output = screenName || currentScreen;
        view = name;
        if (name !== "nimb")
            keyboardIsland = false;
        opened(name);
    }

    function toggle(name, screenName) {
        const screen = screenName || currentScreen;
        if (!winHelp && view === name && output === screen) {
            close();
        } else {
            if (name === "settings") route = "home";
            keyboardIsland = name === "nimb";
            blockHover = false;
            open(name, screen);
        }
    }

    function close() {
        dismiss.stop();
        blockHover = view === "nimb" && inside;
        keyboardIsland = false;
        view = "";
        winHelp = false;
        closed();
    }

    function hover(screenName, onTrigger, entered) {
        if (view === "nimb" && output !== screenName && entered && onTrigger && !dragging) {
            islandInside = false;
            blockHover = false;
            output = screenName;
        }
        if (view && (view !== "nimb" || output !== screenName))
            return;
        if (onTrigger)
            triggerInside = entered;
        else
            islandInside = entered;
        if (entered && !blockHover) {
            keyboardIsland = false;
            if (view !== "nimb")
                open("nimb", screenName);
        }
        reconcile();
    }

    function reconcile() {
        if (!inside)
            blockHover = false;
        if (view === "nimb" && !inside && !keyboardIsland)
            dismiss.restart();
        else
            dismiss.stop();
    }

    onDraggingChanged: reconcile()

    Timer {
        id: dismiss
        interval: Theme.closeDelay
        onTriggered: if (root.view === "nimb" && !root.inside) root.close()
    }
    Connections {
        target: Niri
        function onOverview() { root.close(); }
        function onDesktopActivated(output) {
            if (root.view === "nimb" && root.output === output && !root.dragging)
                root.close();
        }
    }
}
