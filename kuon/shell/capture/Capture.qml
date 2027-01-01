pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

// Freeze before mapping the first overlay. No output should contain a
// selection toolbar from another one.
Scope {
    id: session
    property var data: ({})
    property string error: ""
    property bool busy: false
    property bool finished: false
    readonly property bool open: Ui.view === "capture"
    readonly property bool closing: Ui.capturePhase === "closing"
    // Let the helper leave its context manager before the Loader destroys
    // QProcess. Destroying it immediately can send SIGKILL before cleanup.
    onClosingChanged: {
        if (!closing) return;
        if (client.running) client.stdinEnabled = false;
        else Ui.capturePhase = "";
    }

    function show(payload) {
        data = payload;
        error = payload.error || "";
        const screen = Quickshell.screens.find(s => s.name === Ui.currentScreen && data.frames?.[s.name])
            || Quickshell.screens.find(s => data.frames?.[s.name]) || Quickshell.screens[0];
        if (!screen) {
            Ui.capturePhase = "";
            return;
        }
        Ui.open("capture", screen.name);
        Ui.capturePhase = error ? "error" : "select";
    }
    function fail() {
        busy = false;
        error = "export";
    }
    function submit(action, selection, ink) {
        if (busy || !client.running) return;
        busy = true;
        error = "";
        const request = {action, output: Ui.output, window: Ui.capturePhase === "window",
            box: [selection.x, selection.y, selection.width, selection.height], annotated: !!ink};
        if (!ink) {
            client.write(JSON.stringify(request) + "\n");
            return;
        }
        // Never send the screen, border, caret or toolbar through Qt's
        // offscreen renderer. Only user marks need rasterization.
        if (!ink.render(selection, result => {
            if (!session.open) return;
            if (result.saveToFile(session.data.ink)) client.write(JSON.stringify(request) + "\n");
            else session.fail();
        })) fail();
    }
    function fallback() {
        Ui.close();
        Qt.callLater(Niri.action, "Screenshot", {show_pointer:false});
    }
    Connections {
        target: Displays
        function onGeometryChanged() { if (session.open) Ui.close(); }
    }
    Process {
        id: client
        command: ["/usr/bin/python3", "-IB", Prefs.base + "/lib/capture.py"]
        stdinEnabled: true
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (session.closing) return;
                const message = JSON.parse(line);
                if (message.done) {
                    session.finished = true;
                    Ui.close();
                } else if (!session.open) session.show(message);
                else session.fail();
            }
        }
        onExited: {
            if (session.closing || session.finished) Ui.capturePhase = "";
            else if (Ui.capturePhase) {
                if (!session.open) session.show({error:"backend"});
                else if (Ui.capturePhase !== "error") session.fail();
            }
        }
    }
    Variants {
        model: Quickshell.screens
        CaptureView {
            required property ShellScreen modelData
            screen: modelData
            outputName: modelData.name
            controller: session
        }
    }
}
