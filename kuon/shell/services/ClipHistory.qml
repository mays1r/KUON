pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../clipboard/History.js" as History

Singleton {
    id: root
    readonly property string mode: Personal.loaded ? (Prefs.desktop.clipboard || "off") : "off"
    readonly property bool enabled: mode === "on" || mode === "paused"
    readonly property bool paused: mode === "paused"
    readonly property bool watch: mode === "on" && !resetting
    property bool resetting: false
    property bool ready: false
    property bool failed: false
    property var entries: []
    property int serial: 0

    function setMode(value) {
        Personal.request("clipboard", value);
    }

    function remove(item) {
        entries = entries.filter(e => e !== item);
    }

    function pin(item) {
        entries = History.togglePin(entries, item);
    }

    function clearAll() {
        // Drop even a slow transfer that started before Clear.
        if (watch) {
            resetting = true;
            Qt.callLater(() => { root.resetting = false; });
        }
        entries = [];
    }

    function choose(item) {
        if (!item || !entries.includes(item)) return;
        Quickshell.clipboardText = item.text;
        Ui.close();
    }

    function receive(line) {
        if (!watch) return;
        let event;
        try { event = JSON.parse(line); } catch (_) { return; }
        if (event.ready === true) ready = true;
        else if (ready && typeof event.text === "string")
            entries = History.remember(entries, event.text, ++serial);
    }

    onEnabledChanged: if (!enabled) entries = []
    onWatchChanged: {
        ready = false;
        failed = false;
    }
    LazyLoader {
        active: root.watch
        component: Process {
            command: ["/usr/bin/python3", "-ISBu", Prefs.base + "/lib/clipboard.py"]
            running: true
            stdout: SplitParser { onRead: line => root.receive(line) }
            onExited: if (root.watch) {
                root.ready = false;
                root.failed = true;
            }
            Component.onDestruction: running = false
        }
    }
}
