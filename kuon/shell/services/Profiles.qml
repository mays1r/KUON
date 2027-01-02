pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// A restore continues safely if the user closes Settings while files are staged.
Singleton {
    id: root
    property var items: []
    property string selected: ""
    property string folder: ""
    property string home: ""
    property string repo: ""
    property string operation: ""
    property string error: ""
    property string done: ""
    property string exported: ""
    property var review: null
    readonly property bool busy: worker.running || Personal.busy || Displays.pending
    readonly property bool opened: Ui.view === "settings" && Ui.route === "backups"
    property bool pickPreset: false
    property bool waitingForReview: false
    onOpenedChanged: if (!opened) {
        review = null;
        waitingForReview = false;
    }

    function request(action, args) {
        if (busy || !opened) return;
        error = "";
        done = "";
        review = null;
        operation = action;
        waitingForReview = ["inspect", "pull", "push"].includes(action);
        Prefs.restoring = action === "restore" || (action === "pull" && args?.includes("--confirm") === true);
        worker.exec(["/usr/bin/python3", "-IB", Prefs.base + "/lib/backups.py", action, ...(args || [])]);
    }
    function confirm(action) {
        if (!review || !opened || busy) return;
        if (review.remote) {
            if (review.remote === action && review.repo === repo)
                request(action, [review.repo, review.scope, "--confirm", review.token]);
        } else request(action, [review.path, "--confirm", review.token]);
    }
    function finish(reply) {
        Prefs.restoring = false;
        if (!reply.ok) {
            error = reply.error || "access";
            return;
        }
        repo = reply.repo || "";
        items = reply.items;
        folder = reply.folder;
        home = reply.home;
        if (reply.saved) selected = reply.saved;
        if (!items.some(item => item.path === selected)) selected = items[0]?.path || "";
        if (reply.review && opened && waitingForReview) review = reply.review;
        if (operation === "export") exported = reply.exported;
        if (reply.settings && (operation === "restore" || operation === "pull")) {
            Prefs.data = reply.settings;
            Prefs.desktop = reply.desktop;
            Prefs.personal = reply.personal;
            Prefs.error = false;
            Personal.message = "";
        }
        done = reply.review || operation === "list" ? "" : reply.addedPreset ? "preset" : operation;
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                let result = {};
                try { result = JSON.parse(text); } catch (e) { result.error = "access"; }
                root.finish(result);
            }
        }
    }
}
