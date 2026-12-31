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
    readonly property var system: host.item
    readonly property var network: link.item
    readonly property bool scheduled: wake.running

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
        for (const feed of [system, network]) {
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
        onPeriodChanged: {
            due = 0;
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
            onRead: { stat.sample(); mem.sample(); }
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
            period: link.delay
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
                    traffic.counters = Samples.network(text(), traffic.device, traffic.counters, Date.now(), traffic.period);
                    traffic.count++;
                }
                onLoadFailed: traffic.counters = null
            }
        }
    }
}
