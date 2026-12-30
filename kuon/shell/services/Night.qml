pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool available: false
    property bool failed: false
    property int level: 0
    property int requested: 0
    readonly property bool busy: probe.running || requested !== level
    readonly property var command: ["/usr/bin/python3", "-IB", Prefs.base + "/lib/gamma.py"]
    function check() {
        if (!Prefs.preview && !busy && !gamma.running)
            probe.exec([...command, "0"]);
    }
    function choose(value) {
        if (Prefs.preview || busy) return;
        failed = false;
        requested = value;
        if (gamma.running) gamma.write("stop\n");
        else start();
    }
    function start() {
        if (requested > 0) gamma.exec([...command, String(requested)]);
        else if (Prefs.desktop.night !== 0) Personal.request("night", 0);
    }
    function restore() {
        if (!Prefs.preview && Personal.loaded && Prefs.desktop.night) choose(Prefs.desktop.night);
    }
    Component.onCompleted: restore()
    Connections {
        target: Personal
        function onLoadedChanged() { root.restore(); }
    }
    Process {
        id: probe
        onExited: code => root.available = code === 0
    }
    Process {
        id: gamma
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (line === "active") {
                    root.available = true;
                    root.level = root.requested;
                    if (Prefs.desktop.night !== root.level) Personal.request("night", root.level);
                }
            }
        }
        onExited: code => {
            root.level = 0;
            if (code !== 0) {
                root.requested = 0;
                root.failed = true;
                root.available = false;
            } else Qt.callLater(root.start);
        }
    }
}
