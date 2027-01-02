pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import "../services"
import "Samples.js" as Samples

// One deadline timer per session. Loader ownership bounds all file reads
// to the lifetime of interested modules, independently of screen count.
Item {
    id: root
    required property var clients
    required property var islandClients
    readonly property var system: host.item
    readonly property var network: link.item
    readonly property var thermal: sensor.item
    readonly property bool scheduled: wake.running
    function collapsed(id) {
        return islandClients.includes(id) && (Ui.view !== "nimb" || (!!Ui.nimbDetail && Ui.nimbDetail !== id));
    }

    function period(feed) {
        let fastest = Infinity;
        for (const plugin of Object.values(clients)) {
            if (plugin.feeds.includes(feed))
                fastest = Math.min(fastest, plugin.options.interval || 2);
        }
        return Number.isFinite(fastest) ? 1000 * Math.max(1, fastest) : 0;
    }

    function schedule() {
        wake.stop();
        const now = Date.now();
        let next = Infinity;
        for (const feed of [system, network, thermal]) {
            if (!feed || !feed.period) continue;
            if (feed.due <= now || feed.due > now + feed.period) {
                feed.due = now + feed.period;
                feed.read();
            }
            next = Math.min(next, feed.due);
        }
        if (Number.isFinite(next)) {
            wake.interval = Math.max(1, next - now);
            wake.start();
        }
    }
    Timer { id: wake; onTriggered: root.schedule() }
    component Counter: FileView {
        required property string filename
        preload: true
        printErrors: false
        function sample() {
            // FileView loads on the first path assignment. reload() alone
            // does nothing while a lazy FileView has no loaded file.
            if (path) reload();
            else path = filename;
        }
    }
    component Feed: Item {
        required property int period
        property double due: 0
        property int count: 0
        signal read()
        property int previousPeriod: 0
        onPeriodChanged: {
            // Refresh immediately on reveal. Back off without issuing an extra read.
            due = previousPeriod > 0 && period > previousPeriod ? Date.now() + period : 0;
            previousPeriod = period;
            Qt.callLater(root.schedule);
        }
    }
    Loader {
        id: host
        readonly property int delay: root.period("system")
        active: delay > 0
        onItemChanged: Qt.callLater(root.schedule)
        sourceComponent: Feed {
            id: machine
            period: host.delay
            property var cpu: null
            property var memory: null
            onRead: {
                stat.sample();
                if (root.clients.system) mem.sample();
                else machine.memory = null;
            }
            Counter {
                id: stat
                filename: "/proc/stat"
                onLoaded: { machine.cpu = Samples.cpu(text(), machine.cpu); machine.count++; }
                onLoadFailed: machine.cpu = null
            }
            Counter {
                id: mem
                filename: "/proc/meminfo"
                onLoaded: machine.memory = Samples.memory(text())
                onLoadFailed: machine.memory = null
            }
        }
    }
    Loader {
        id: link
        readonly property int delay: root.period("network")
        active: delay > 0
        onItemChanged: Qt.callLater(root.schedule)
        sourceComponent: Feed {
            id: traffic
            // Two counters establish a rate. Keep a low-rate baseline only
            // when the widget lives in the folded island, never on the panel.
            period: count >= 2 && root.collapsed("network") ? Math.max(10000, link.delay) : link.delay
            property int lastInterval: 0
            property var counters: null
            property string device: ""
            onRead: routes.sample()
            function choose(name) {
                device = name || SystemInfo.network?.name || "";
                net.sample();
            }
            Counter {
                id: routes
                filename: "/proc/net/route"
                onLoaded: traffic.choose(Samples.route(text()))
                onLoadFailed: traffic.choose("")
            }
            Counter {
                id: net
                filename: "/proc/net/dev"
                onLoaded: {
                    // An interval spent folded is still a valid baseline for
                    // the first visible rate, even with a one-second cadence.
                    const interval = Math.max(traffic.period, traffic.lastInterval);
                    traffic.counters = Samples.network(text(), traffic.device, traffic.counters, Date.now(), interval);
                    traffic.count++;
                    traffic.lastInterval = traffic.period;
                }
                onLoadFailed: traffic.counters = null
            }
        }
    }
    Loader {
        id: sensor
        readonly property int delay: root.period("thermal")
        active: delay > 0
        onItemChanged: Qt.callLater(root.schedule)
        sourceComponent: Feed {
            id: packageFeed
            property string path: ""
            property string channel: ""
            property bool discovering: true
            property var degrees: null
            period: !path || root.collapsed("thermal") ? 0 : sensor.delay
            onRead: thermometer.sample()
            Process {
                running: true
                command: ["/usr/bin/python3", "-ISB", Prefs.base + "/lib/thermal.py"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const result = JSON.parse(text || "{}");
                        packageFeed.channel = result.source || "";
                        packageFeed.path = result.path || "";
                        packageFeed.discovering = false;
                    }
                }
                onExited: packageFeed.discovering = false
            }
            Counter {
                id: thermometer
                filename: packageFeed.path
                onLoaded: {
                    packageFeed.degrees = Samples.degrees(text());
                    packageFeed.count++;
                }
                // A removed sensor stays dormant until the next activation.
                onLoadFailed: {
                    packageFeed.degrees = null;
                    packageFeed.path = "";
                }
            }
        }
    }
}
