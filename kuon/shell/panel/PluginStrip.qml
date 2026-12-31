pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../components"
import "../theme"

Item {
    id: strip
    required property var ids
    required property string outputName
    required property int limit
    required property bool compact
    readonly property int count: ids.length
    height: Theme.buttonHeight
    clip: true
    width: offset(count)
    Behavior on width { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }

    function extent(key) {
        const module = Extensions.live[key];
        if (!module) return 0;
        return Math.min(limit, compact || limit < module.normalWidth ? module.compactWidth : module.normalWidth);
    }
    function offset(end) {
        let total = 0;
        for (let i = 0; i < end; ++i) total += extent(ids[i]);
        return total;
    }

    Repeater {
        model: Extensions.catalog.length
        delegate: Loader {
            id: slot
            required property int index
            readonly property var spec: Extensions.catalog[index]
            readonly property string key: spec?.id || ""
            readonly property int rank: strip.ids.indexOf(key)
            readonly property var runtime: rank < 0 ? null : Extensions.live[key]
            readonly property bool fits: !!runtime && width >= runtime.compactWidth
            active: !!runtime
            visible: active
            x: strip.offset(rank)
            width: active ? strip.extent(key) : 0
            height: strip.height
            Behavior on x { enabled: slot.active; NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
            sourceComponent: Hit {
                selected: Ui.plugin === slot.key && Ui.output === strip.outputName
                description: slot.runtime?.description || Extensions.label(slot.spec?.name)
                onClicked: {
                    Ui.pluginCenter = mapToItem(null, width / 2, 0).x;
                    Ui.toggle("plugin:" + slot.key, strip.outputName);
                }
                Loader {
                    anchors.fill: parent
                    active: slot.fits
                    sourceComponent: active ? slot.runtime.widget : null
                }
                Icon {
                    visible: !slot.fits
                    anchors.centerIn: parent
                    name: slot.spec?.icon || ""
                    size: Math.min(17, Math.max(0, parent.width - 4))
                    ink: Theme.rose
                }
                Rectangle {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 1; height: 16; color: Theme.line
                }
                NumberAnimation on opacity {
                    from: 0; to: 1; duration: Prefs.duration; easing.type: Easing.OutCubic
                }
            }
        }
    }
}
