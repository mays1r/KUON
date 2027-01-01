pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.UPower

Singleton {
    id: root
    readonly property string helper: Prefs.base + "/lib/machine.py"
    readonly property var args: ["/usr/bin/python3", "-IB", helper]
    property bool inbox: false
    property bool lightError: false
    property var machine: ({})
    property var power: []
    property string powerError: ""
    property var light: null
    property int pending: -1
    property int refreshed: 0
    readonly property bool hasBattery: battery?.isPresent ?? false
    readonly property var battery: UPower.displayDevice
    readonly property var deviceModel: Networking.devices
    readonly property var network: deviceModel.values.find(dev => dev.connected)
    readonly property bool networkAvailable: Networking.backend !== NetworkBackendType.None
    readonly property bool wifi: network?.type === DeviceType.Wifi
    readonly property string connection: !networkAvailable ? Prefs.tr("Нет сервиса сети", "Network unavailable")
        : !network ? Prefs.tr("Нет сети", "Offline")
        : wifi ? (network.networks.values.find(n => n.connected)?.name || "Wi-Fi")
        : "Ethernet"
    readonly property var keys: parseKeys(keyFile.text() + "\n" + (Prefs.controls === "release" ? releaseFile.text() : ""))
    readonly property real memoryLoad: machine.memory && machine.available
        ? 1 - machine.available / machine.memory : -1

    function parseKeys(kdl) {
        const groups = {};
        for (const line of kdl.split("\n")) {
            const match = /^\s*(\S+)\s+.*\}\s+\/\/ (\w+)\s*$/.exec(line);
            if (!match)
                continue;
            if (match[1] === "Super" && !Prefs.nativeWin)
                continue;
            if ((match[1] === "Mod+S" && match[2] === "settings" && Prefs.remappedS)
                || (match[1] === "Mod+V" && match[2] === "clipboard" && Prefs.remappedV)
                || (match[1] === "Mod+E" && match[2] === "files" && Prefs.remappedE))
                continue;
            if (!groups[match[2]]) groups[match[2]] = [];
            const custom = Prefs.desktop[match[2] + "Key"];
            groups[match[2]].push(custom && /^Mod\+[A-Z]$/.test(match[1]) ? "Mod+" + custom : match[1]);
        }
        if (WinKey.available && !Prefs.nativeWin && groups.start) groups.start.push("Super");
        if (Prefs.controls === "xkb" && groups.language)
            groups.language.unshift("Alt+Shift");
        return Object.keys(groups).map(key => ({key: key, combos: groups[key]}));
    }

    function refresh() {
        if (!snapshot.running && (Date.now() / 1000 - refreshed > 5)) {
            refreshed = Math.floor(Date.now() / 1000);
            snapshot.running = true;
        }
    }

    function refreshFeatures() {
        if (!features.running) features.running = true;
    }

    function readBrightness() {
        if (!Prefs.preview && !brightness.running)
            brightness.exec([...args, "brightness"]);
    }

    function setBrightness(value) {
        if (!light)
            return;
        const pct = Math.max(1, Math.min(100, Math.round(value)));
        if (brightness.running)
            pending = pct;
        else
            brightness.exec([...args, "brightness", String(pct)]);
    }

    function confirm(action) {
        powerError = "";
        if (action === "logout") {
            Niri.action("Quit", {skip_confirmation: true});
        } else if (!Prefs.preview && power.includes(action) && !powerCommand.running) {
            powerCommand.exec(["/usr/bin/systemctl", action]);
        }
    }

    FileView {
        id: keyFile
        path: Prefs.base + "/niri/bindings.kdl"
        blockLoading: true
    }
    FileView {
        id: releaseFile
        path: Prefs.controls === "release" ? Prefs.base + "/niri/release.kdl" : ""
        blockLoading: true
    }
    Process {
        id: snapshot
        command: [...root.args, "info"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) root.machine = JSON.parse(text)
        }
    }
    Process {
        id: features
        running: true
        command: [...root.args, "features"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) return;
                const data = JSON.parse(text);
                root.light = data.backlight;
                root.power = data.power;
                root.inbox = data.inbox;
            }
        }
    }
    Process {
        id: brightness
        stdout: StdioCollector {
            onStreamFinished: root.light = text.trim() ? JSON.parse(text) : null
        }
        onExited: code => {
            root.lightError = code !== 0;
            if (code !== 0) root.light = null;
            if (root.pending !== -1) {
                const next = root.pending;
                root.pending = -1;
                Qt.callLater(root.setBrightness, next);
            }
        }
    }
    Process {
        id: powerCommand
        onExited: code => {
            if (code !== 0)
                root.powerError = Prefs.tr("Система отклонила запрос", "The system declined the request");
        }
    }
    Component.onCompleted: refresh()
}
