pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Singleton {
    id: root

    // Niri 26.04 IPC has no fullscreen bit. Use the Wayland toplevel flag
    // and the full tile (also covers letterboxed, fixed-size clients).
    readonly property bool fullscreen: {
        if (ToplevelManager.activeToplevel?.fullscreen) return true;
        const focused = Niri.windows.find(w => w.is_focused);
        const size = focused?.layout?.tile_size;
        const screen = Quickshell.screens.find(s => s.name === Niri.focusedOutput);
        return !!(size && screen && size[0] >= screen.width - 1 && size[1] >= screen.height - 1);
    }
    readonly property bool allowed: Niri.ready && !fullscreen
    // Reload the on-disk consent first. The login environment may predate a restore.
    readonly property bool optedIn: !Prefs.preview && Personal.loaded && Prefs.desktop.winMode === "gestures"
    readonly property bool watch: optedIn && allowed
    property string status: "off"
    readonly property bool listening: watch && status === "ready"
    readonly property bool available: Prefs.nativeWin || listening

    // For a release-capable Niri, keep its chord cancellation (including
    // mouse buttons). Match one compositor release with one short gesture
    // in either order. Neither a hold nor a missing confirmation is a tap.
    property string pending: ""
    Timer { id: expiry; interval: 300; onTriggered: root.pending = "" }
    function confirm(origin) {
        if (pending && pending !== origin) {
            pending = "";
            expiry.stop();
            Ui.toggle("start");
        } else {
            pending = origin;
            expiry.restart();
        }
    }
    function nativeRelease() {
        if (!allowed || !Prefs.nativeWin || Ui.winHelp) return;
        if (!optedIn || status === "denied" || status === "missing") Ui.toggle("start");
        else if (listening) confirm("native");
    }
    function cancel() {
        pending = "";
        expiry.stop();
        Ui.hideWinHelp();
    }
    function receive(message) {
        if (!watch) return;
        if (["ready", "inactive", "denied", "missing", "session"].includes(message)) {
            cancel();
            status = message;
        } else if (message === "hide") cancel();
        else if (listening && message === "help") {
            pending = "";
            Ui.showWinHelp();
        } else if (listening && message === "start") {
            if (Prefs.nativeWin) confirm("gesture");
            else Ui.toggle("start");
        }
    }
    onWatchChanged: {
        cancel();
        status = watch ? "waiting" : "off";
    }
    LazyLoader {
        active: root.watch
        component: Process {
            command: ["/usr/bin/python3", "-IB", Prefs.base + "/lib/win_key.py"]
            running: true
            stdout: SplitParser { onRead: message => root.receive(message) }
            onExited: if (root.watch) root.receive("session")
            Component.onDestruction: running = false
        }
    }
}
