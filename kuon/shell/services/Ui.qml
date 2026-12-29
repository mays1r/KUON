pragma Singleton

import QtQuick
import Quickshell
import "../theme"

Singleton {
    id: root
    property string view: ""
    property string output: ""
    property bool triggerInside: false
    property bool islandInside: false
    property bool dragging: false
    property bool keyboardIsland: false
    property bool blockHover: false
    readonly property bool inside: triggerInside || islandInside || dragging
    readonly property string currentScreen: Niri.focusedOutput || Quickshell.screens[0]?.name || ""
    signal opened(string name)
    signal closed()

    function open(name, screenName) {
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
        if (view === name && output === screen) {
            close();
        } else {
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
