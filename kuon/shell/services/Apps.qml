pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "Catalog.js" as Catalog

Singleton {
    id: root
    readonly property string helper: Prefs.base + "/lib/apps.py"
    property var entries: []
    property bool loaded: false
    property string error: ""
    readonly property var all: Catalog.build(entries, Prefs.ru)
    readonly property var pins: Prefs.data.favorites ?? Catalog.suggested(all)
    readonly property var favorites: pins.map(id => all.find(a => a.id === id)).filter(Boolean)
    // Quickshell watches the XDG directories. GIO handles visibility, TryExec
    // and locale keys, including desktop files hidden by a higher priority ID.
    readonly property var watched: DesktopEntries.applications.values
    onWatchedChanged: refresh.restart()

    function matches(query) { return Catalog.search(all, query); }

    function toggleFavorite(id) {
        let next = favorites.map(app => app.id);
        if (next.includes(id))
            next = next.filter(value => value !== id);
        else if (next.length < 8)
            next.push(id);
        else
            return;
        Prefs.change("favorites", next);
    }

    function browser() { openDefault("browser"); }

    function openDefault(role) {
        if (starter.running)
            return;
        error = "";
        starter.exec(["/usr/bin/python3", "-IB", helper, role]);
        Ui.close();
    }

    function launch(app) {
        if (!app || starter.running)
            return;
        error = "";
        starter.exec(["/usr/bin/python3", "-IB", helper, "run", app.id]);
        Ui.close();
    }

    function forWindow(appId) {
        const key = (appId || "").toLowerCase();
        return all.find(app => [app.id.slice(0, -8), app.exe, app.className]
                        .some(id => id && id.toLowerCase() === key));
    }

    Timer {
        id: refresh
        interval: 100
        onTriggered: {
            if (reader.running) restart();
            else reader.running = true;
        }
    }
    Process {
        id: reader
        running: true
        command: ["/usr/bin/python3", "-IB", root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.entries = JSON.parse(text);
                    root.loaded = true;
                } catch (e) {
                    root.error = Prefs.tr("Каталог недоступен", "Catalog unavailable");
                }
            }
        }
    }
    Process {
        id: starter
        onExited: code => {
            if (code !== 0) {
                root.error = Prefs.tr("Не удалось запустить приложение", "Could not start application");
                refresh.restart();
            }
        }
    }
    Timer {
        interval: 4000
        running: root.error !== ""
        onTriggered: root.error = ""
    }
}
