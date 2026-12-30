pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string geometry: Quickshell.screens.map(s => [s.name, s.width, s.height, s.devicePixelRatio].join("/")).join(";")
    readonly property bool opened: Ui.view === "settings" && Ui.route === "display"
    property var outputs: []
    property bool available: true
    property string status: ""
    property int seconds: 0
    property string target: ""
    readonly property bool pending: trial.running
    readonly property bool confirming: pending && status === "confirm"
    readonly property string result: {
        switch (status) {
        case "saved": return Prefs.tr("Режим подтверждён и сохранён.", "Display setting confirmed and saved.");
        case "reverted": return Prefs.tr("Возвращён прежний режим.", "Previous mode restored.");
        case "restoreFailed": return Prefs.tr("Не удалось подтвердить возврат режима. Проверьте монитор и войдите заново.", "Could not verify restoration. Check the monitor and sign in again.");
        case "error": return Prefs.tr("Режим недоступен или не подтверждён Niri.", "Mode unavailable or not confirmed by Niri.");
        default: return "";
        }
    }
    onGeometryChanged: if (opened) schedule.restart()
    onOpenedChanged: if (!opened && pending) respond(false)
    function refresh() {
        if (!reader.running)
            reader.exec([Quickshell.env("KUON_NIRI"), "msg", "-j", "outputs"]);
        else schedule.restart();
    }
    function apply(name, value) {
        if (Prefs.preview || pending || !opened) return;
        status = "applying";
        target = name;
        trial.exec(["/usr/bin/python3", "-IB", Prefs.base + "/lib/display.py", "try", name, JSON.stringify(value)]);
    }
    function respond(keep) {
        if (pending && (confirming || !keep)) {
            trial.write(keep ? "keep\n" : "undo\n");
            status = "applying";
        }
    }
    Timer { id: schedule; interval: 240; onTriggered: if (root.opened) root.refresh() }
    Timer {
        interval: 1000; repeat: true; running: root.confirming
        onTriggered: if (root.seconds > 0) root.seconds--
    }
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.outputs = Object.keys(data).sort().map(name => data[name]);
                    root.available = true;
                } catch (e) {
                    root.outputs = [];
                    root.available = false;
                }
            }
        }
    }
    Process {
        id: trial
        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => {
                const reply = JSON.parse(data);
                root.seconds = reply.seconds || 0;
                root.status = reply.status;
                if (reply.status === "confirm") {
                    if (!root.opened) root.respond(false);
                    else root.refresh();
                }
            }
        }
        onExited: code => {
            if (code !== 0 || ["confirm","applying"].includes(root.status)) root.status = "error";
            root.refresh();
        }
    }
}
