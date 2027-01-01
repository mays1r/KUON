pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property var helper: ["/usr/bin/python3", "-IB", Prefs.base + "/lib/personal.py"]
    property bool loaded: false
    property bool touchpad: false
    property var gallery: []
    property var themes: []
    property var sizes: [16, 20, 24, 28, 32, 36, 40, 48, 56, 64]
    property var variants: []
    property var frames: []
    property bool previewError: false
    property string message: ""
    property bool failed: false
    property string action: ""
    property var queue: []
    readonly property bool busy: writer.running || queue.length > 0
    signal applied(string key)

    function request(key, value) {
        if (Prefs.restoring) return;
        if (writer.running) {
            queue = queue.filter(p => key === "plugin" || p.key !== key).concat([{key: key, value: value}]);
            return;
        }
        message = "";
        failed = false;
        action = key;
        writer.exec([...helper, key, JSON.stringify(value)]);
    }
    function listWalls() {
        if (!walls.running) walls.exec([...helper, "gallery"]);
    }
    function listThemes() {
        if (!catalog.running)
            catalog.exec([...helper, "themes"]);
    }
    function preview(theme, size) {
        root.frames = [];
        root.previewError = false;
        cursor.pending = theme ? JSON.stringify({theme:theme, size:size}) : "";
        if (!cursor.running) cursor.next();
    }

    Process {
        running: true
        command: [...root.helper, "load"]
        stdout: StdioCollector {
            onStreamFinished: {
                const info = JSON.parse(text || "{}");
                if (info.ok) {
                    root.touchpad = info.touchpad;
                    if (!root.action) {
                        Prefs.personal = info.state;
                        Prefs.desktop = info.desktop;
                    }
                    root.loaded = true;
                }
            }
        }
    }
    Process {
        id: walls
        stdout: StdioCollector {
            onStreamFinished: {
                const info = JSON.parse(text || "{}");
                if (info.ok && !root.busy) root.gallery = info.gallery;
            }
        }
    }
    Process {
        id: catalog
        stdout: StdioCollector {
            onStreamFinished: {
                const info = JSON.parse(text || "{}");
                root.variants = info.variants || [];
                root.themes = info.themes || [];
                if (info.sizes) root.sizes = info.sizes;
            }
        }
    }
    Process {
        id: cursor
        property string pending: ""
        function next() {
            if (!pending) return;
            const value = pending;
            pending = "";
            exec([...root.helper, "preview", value]);
        }
        onExited: next()
        stdout: StdioCollector {
            onStreamFinished: {
                const info = JSON.parse(text || "{}");
                if (!cursor.pending) {
                    root.frames = info.frames || [];
                    root.previewError = !root.frames.length;
                }
            }
        }
    }
    Process {
        id: writer
        onExited: {
            if (root.queue.length) {
                const p = root.queue[0];
                root.queue = root.queue.slice(1);
                root.request(p.key, p.value);
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const info = JSON.parse(text || "{}");
                root.failed = !info.ok;
                if (!info.ok) {
                    root.message = info.error === "conflict"
                        ? Prefs.tr("Сочетание уже занято. Выберите другую клавишу.", "Shortcut in use. Choose another key.")
                        : info.error === "restore"
                        ? Prefs.tr("Не удалось восстановить параметры. Войдите заново.", "Restore failed. Sign in again.")
                        : info.error === "full"
                        ? Prefs.tr("В профиле нет места для новых обоев.", "No room in the profile for more images.")
                        : root.action === "folder"
                        ? Prefs.tr("Не удалось прочитать папку.", "Could not read folder.")
                        : root.action === "import" || root.action === "wall"
                        ? Prefs.tr("Нужен локальный PNG или JPEG до 32 МиБ.", "Choose a local PNG or JPEG up to 32 MiB.")
                        : Prefs.tr("Изменения не применены. Проверьте параметры.", "Could not apply. Check the settings.");
                    return;
                }
                Prefs.personal = info.state;
                Prefs.desktop = info.desktop;
                if (root.action === "animations")
                    Prefs.data = Object.assign({}, Prefs.data, {animations:info.motion});
                if (info.gallery) root.gallery = info.gallery;
                root.message = info.report
                    ? Prefs.tr("Добавлено ", "Added ") + info.report.added + Prefs.tr("   ·   Пропущено ", "   ·   Skipped ") + info.report.skipped
                    : Prefs.tr("Сохранено", "Saved");
                root.applied(root.action);
                clearMessage.restart();
            }
        }
    }
    Timer { id: clearMessage; interval: 2200; onTriggered: if (!root.failed) root.message = "" }
}
