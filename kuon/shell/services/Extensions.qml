pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtQml.Models
import Quickshell
import "../plugins"

Singleton {
    id: root
    readonly property var catalog: Prefs.desktop.plugins?.catalog || []
    readonly property var order: Prefs.desktop.plugins?.order || []
    readonly property bool inSession: Personal.loaded && Niri.ready && !!Prefs.base &&
        ["0", "1"].includes(Quickshell.env("KUON_PREVIEW"))
    property var live: ({})
    property var errors: ({})
    readonly property var samples: sampler.item
    readonly property var activeIds: order.filter(id => !!live[id])
    readonly property var left: activeIds.filter(id => info(id).state.position === "left")
    readonly property var right: activeIds.filter(id => info(id).state.position === "right")
    readonly property var nimb: activeIds.filter(id => info(id).state.position === "nimb")

    function info(id) { return catalog.find(entry => entry.id === id); }
    function label(pair) { return pair ? pair[Prefs.ru ? 0 : 1] : ""; }
    function set(id, field, value) { Personal.request("plugin", [id, field, value]); }
    function status() {
        return {loaded: activeIds, left, right, nimb, cat: live.cat?.activity ?? "", errors: Object.keys(errors),
                sampling: samples?.scheduled || false,
                temperatureReads: samples?.thermal?.count || 0, hasSensor: !!samples?.thermal?.path,
                systemReads: samples?.system?.count || 0, networkReads: samples?.network?.count || 0,
                cpuReady: samples?.system?.cpu?.percent != null,
                memoryReady: !!samples?.system?.memory, ratesReady: samples?.network?.counters?.down != null};
    }

    Loader {
        id: sampler
        active: Object.keys(root.live).length > 0
        sourceComponent: Sampler { clients: root.live; islandClients: root.nimb }
    }
    // The registry stays in package order. Moving a button never restarts a module.
    Instantiator {
        model: root.catalog.length
        delegate: Loader {
            id: unit
            required property int index
            readonly property var spec: root.catalog[index]
            readonly property string key: spec?.id || ""
            readonly property bool wanted: root.inSession && !!spec?.available && !!spec?.state.enabled
            property string mounted: ""
            property bool ready: false
            active: false

            function unmount() {
                const plugin = root.live[mounted];
                if (mounted && plugin) {
                    if (Ui.plugin === mounted) Ui.close();
                    if (Ui.nimbDetail === mounted) Ui.nimbDetail = "";
                    const rest = Object.assign({}, root.live);
                    delete rest[mounted];
                    root.live = rest;
                    try { plugin.stop(); } catch (e) { console.warn("KUON plugin stop:", mounted, e); }
                }
                mounted = "";
                active = false;
                source = "";
            }
            function fail() {
                root.errors = Object.assign({}, root.errors, {[key]: true});
                unmount();
            }
            function sync() {
                if (!ready) return;
                if (!wanted || mounted !== key) unmount();
                if (!wanted || active) return;
                const flags = Object.assign({}, root.errors);
                delete flags[key];
                root.errors = flags;
                // Only verified built-in basenames are accepted. No profile URL.
                if (spec.api !== 1 || !/^[A-Z][A-Za-z0-9]*$/.test(spec.module)) {
                    fail();
                    return;
                }
                source = Qt.resolvedUrl("../plugins/" + spec.module + ".qml");
                active = true;
            }
            onWantedChanged: sync()
            onKeyChanged: if (ready) Qt.callLater(sync)
            Component.onCompleted: { ready = true; sync(); }
            Component.onDestruction: unmount()
            onStatusChanged: if (status === Loader.Error) fail()
            onLoaded: {
                const plugin = item as Plugin;
                if (!plugin || plugin.api !== spec.api || plugin.pluginId !== key
                        || !plugin.widget || !plugin.details || (spec.positions.includes("nimb") && !plugin.island)) {
                    fail();
                    return;
                }
                plugin.options = Qt.binding(() => unit.spec.state.options);
                plugin.samples = Qt.binding(() => root.samples);
                mounted = key;
                root.live = Object.assign({}, root.live, {[key]: plugin});
                try { plugin.start(); } catch (e) { fail(); }
            }
        }
    }
}
