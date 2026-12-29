pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") || ""
    property var spaces: []
    property var windows: []
    property string error: ""
    readonly property bool ready: stream.connected && requests.connected && spaces.length > 0
    readonly property string focusedOutput: spaces.find(s => s.is_focused)?.output || ""
    signal overview()
    signal desktopActivated(string output)

    function onOutput(name) {
        return spaces.filter(s => s.output === name).sort((a, b) => a.idx - b.idx);
    }

    function onWorkspace(id) {
        return windows.filter(w => w.workspace_id === id);
    }

    function action(name, fields) {
        if (!requests.connected)
            return;
        let command = {};
        command[name] = fields || {};
        requests.write(JSON.stringify({Action: command}) + "\n");
        requests.flush();
    }

    function loadMotion(enabled) {
        const config = Prefs.preview ? (enabled ? "preview" : "preview-reduced")
                                     : (enabled ? "config" : "reduced");
        const prefix = Prefs.controls === "base" ? "" : Prefs.controls + "-";
        action("LoadConfigFile", {path: Prefs.base + "/niri/" + prefix + config + ".kdl"});
    }

    function event(e) {
        if (e.WorkspacesChanged) {
            spaces = e.WorkspacesChanged.workspaces;
        } else if (e.WorkspaceActivated) {
            const a = e.WorkspaceActivated;
            const target = spaces.find(s => s.id === a.id);
            if (!target)
                return;
            spaces = spaces.map(s => Object.assign({}, s, {
                is_active: s.output === target.output ? s.id === a.id : s.is_active,
                is_focused: a.focused ? s.id === a.id : s.is_focused
            }));
            if (a.focused) desktopActivated(target.output);
        } else if (e.WorkspaceActiveWindowChanged) {
            const w = e.WorkspaceActiveWindowChanged;
            const space = spaces.find(s => s.id === w.workspace_id);
            if (space?.is_active && w.active_window_id !== null)
                desktopActivated(space.output);
        } else if (e.WorkspaceUrgencyChanged) {
            const u = e.WorkspaceUrgencyChanged;
            spaces = spaces.map(s => s.id === u.id ? Object.assign({}, s, {is_urgent: u.urgent}) : s);
        } else if (e.WindowsChanged) {
            windows = e.WindowsChanged.windows;
        } else if (e.WindowOpenedOrChanged) {
            const w = e.WindowOpenedOrChanged.window;
            const current = windows.slice();
            const i = current.findIndex(v => v.id === w.id);
            current[i < 0 ? current.length : i] = w;
            windows = w.is_focused ? current.map(v => v.id === w.id ? w : Object.assign({}, v, {is_focused:false})) : current;
        } else if (e.WindowFocusChanged) {
            const focus = e.WindowFocusChanged.id;
            windows = windows.map(w => Object.assign({}, w, {is_focused: w.id === focus}));
        } else if (e.WindowClosed) {
            windows = windows.filter(w => w.id !== e.WindowClosed.id);
        } else if (e.OverviewOpenedOrClosed?.is_open) {
            overview();
        } else if (e.ConfigLoaded) {
            error = e.ConfigLoaded.failed ? "Niri: KDL" : "";
        }
    }

    // EventStream is read-only. The second connection accepts many requests.
    Socket {
        id: stream
        path: root.socketPath
        connected: path.length > 0
        onConnectionStateChanged: {
            if (connected) {
                write('"EventStream"\n');
                flush();
            } else {
                root.spaces = [];
                root.windows = [];
            }
        }
        parser: SplitParser {
            onRead: data => {
                try { root.event(JSON.parse(data)); }
                catch (e) { console.warn("Niri event", e); }
            }
        }
    }

    Socket {
        id: requests
        path: root.socketPath
        connected: path.length > 0
        parser: SplitParser {
            onRead: data => {
                const r = JSON.parse(data);
                if (r.Err)
                    console.warn("Niri action", r.Err);
            }
        }
    }
}
