pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Singleton {
    id: root

    readonly property string base: Quickshell.env("KUON_ROOT") || ""
    readonly property bool preview: Quickshell.env("KUON_PREVIEW") === "1"
    readonly property string controls: Quickshell.env("KUON_CONTROLS") || "base"
    readonly property bool nativeWin: controls === "release" && desktop.winMode !== "off"
    readonly property string mod: preview ? "Alt" : "Win"
    readonly property string version: versionFile.text().trim()
    readonly property var versions: JSON.parse(Quickshell.env("KUON_VERSIONS") || "{}")
    readonly property var defaults: ({version: 1, language: "ru", wallpaper: "grid", animations: true, favorites: null})
    property var data: defaults
    property var desktop: JSON.parse(Quickshell.env("KUON_DESKTOP") || "{}")
    readonly property real zoom: (desktop.size || 100) / 100
    readonly property bool compactStart: desktop.start !== "expanded"
    readonly property var launchKeys: [desktop.terminalKey, desktop.browserKey, desktop.nimbKey]
    readonly property bool remappedS: launchKeys.includes("S")
    readonly property bool remappedV: launchKeys.includes("V")
    readonly property bool remappedE: launchKeys.includes("E")
    readonly property string settingsShortcut: mod + (remappedS ? "+I" : "+S")
    property int panelDraft: 0
    property var themePreview: null
    readonly property var appearance: themePreview || desktop.style?.current || ({})
    readonly property int speed: appearance.speed || desktop.uiSpeed || 100
    readonly property int panelHeight: panelDraft || appearance.height || desktop.panelHeight || 44
    Binding { target: Theme; property: "design"; value: root.appearance }
    Binding { target: Theme; property: "panelHeight"; value: root.panelHeight }
    Connections {
        target: Personal
        function onFailedChanged() {
            if (Personal.failed && Personal.action === "panelHeight"
                    && !Personal.queue.some(request => request.key === "panelHeight")) root.panelDraft = 0;
        }
        function onApplied(key) {
            if (key === "panelHeight" && root.desktop.panelHeight === root.panelDraft) root.panelDraft = 0;
        }
    }
    property var personal: JSON.parse(Quickshell.env("KUON_PERSONAL") || "{}")
    readonly property string wallpaper: personal.wallpaper || data.wallpaper
    readonly property string customImage: personal.imported ? Quickshell.env("KUON_WALLS") + "/" + personal.imported : ""
    function wallSpec(output: string): var {
        const screens = desktop.wallScreens || {};
        if (output && Object.prototype.hasOwnProperty.call(screens, output)) return screens[output];
        return {image:wallpaper === "custom" ? personal.imported : wallpaper,
                fit:desktop.fit || "cover", dim:desktop.wallpaperDim || 0};
    }
    function wallUrl(name: string): string {
        return /^[0-9a-f]{64}\.(png|jpg)$/.test(name) ? Quickshell.env("KUON_WALLS") + "/" + name : "";
    }
    readonly property string homeUri: Quickshell.env("KUON_HOME")
    readonly property bool vintage: data.wallpaper === "higan"
    readonly property bool ru: data.language === "ru"
    readonly property bool motion: data.animations
    readonly property int fast: motion ? Math.round(Theme.reaction * 100 / speed) : 0
    readonly property int duration: motion ? Math.round(Theme.transition * 100 / speed) : 0
    property bool restoring: false
    property bool writable: false
    property bool error: false

    function tr(ruText, enText) {
        return ru ? ruText : enText;
    }

    function change(key, value) {
        if (restoring) return;
        if (!writable || (Personal.busy && Personal.action === "animations")) {
            error = true;
            return;
        }
        if (data[key] === value)
            return;
        let next = Object.assign({}, data);
        next[key] = value;
        error = false;
        file.setText(JSON.stringify(next, null, 2) + "\n");
        if (!error)
            data = next;
    }

    FileView {
        id: file
        path: Quickshell.env("KUON_PROFILE") || ""
        atomicWrites: true
        blockWrites: true
        blockLoading: true
        onSaveFailed: root.error = true
    }

    FileView {
        id: versionFile
        path: root.base + "/VERSION"
        blockLoading: true
    }

    Component.onCompleted: {
        try {
            const stored = JSON.parse(file.text());
            if (stored.version !== 1 || !["ru", "en"].includes(stored.language)
                    || !["grid", "higan"].includes(stored.wallpaper)
                    || typeof stored.animations !== "boolean"
                    || !(stored.favorites === null || Array.isArray(stored.favorites)))
                throw Error("Invalid KUON settings");
            data = stored;
            writable = true;
        } catch (e) {
            console.error(e);
            error = true;
        }
    }
}
