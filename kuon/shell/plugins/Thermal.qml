pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../services"
import "../theme"

Plugin {
    id: monitor
    api: 1
    pluginId: "thermal"
    feeds: ["thermal"]
    normalWidth: 90
    compactWidth: 76
    readonly property var feed: samples?.thermal
    readonly property bool missing: !!feed && !feed.discovering && !feed.path
    readonly property string caption: Prefs.tr("Температура CPU", "CPU temperature")
    readonly property string temperature: feed?.degrees == null ? "—" : options.scale === "F"
        ? Math.round(feed.degrees * 1.8 + 32) + " °F" : Math.round(feed.degrees) + " °C"
    description: caption + " · " + temperature

    widget: Component {
        Item {
            Row {
                spacing: 4
                anchors.centerIn: parent
                Icon { name: "thermal"; size: 16; ink: Theme.rose; anchors.verticalCenter: parent.verticalCenter }
                Meta { text: monitor.temperature; color: Theme.ivory; font.pixelSize: 12 }
            }
        }
    }
    island: Component {
        Item {
            Column {
                anchors.centerIn: parent
                spacing: 5
                Meta {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "CPU  /  °" + monitor.options.scale; font.pixelSize: 11; color: Theme.rose
                }
                Meta {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: monitor.temperature; color: Theme.ivory; font.pixelSize: 17; font.weight: Font.DemiBold
                }
            }
        }
    }
    details: Component {
        Column {
            id: page
            spacing: 12
            Heading { width: page.width; text: monitor.caption; hint: monitor.options.interval + Prefs.tr(" с", " s") }
            Card {
                width: page.width; height: 96; color: Theme.layer; accent: Theme.rose
                Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 31; name: "thermal"; ink: Theme.rose }
                Label {
                    x: 65; anchors.verticalCenter: parent.verticalCenter
                    text: monitor.temperature; color: Theme.ivory; font.pixelSize: 32; font.weight: Font.DemiBold
                }
                Meta {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
                    text: monitor.feed?.channel || ""; font.pixelSize: 11
                }
            }
            Note {
                text: monitor.missing ? Prefs.tr("Нет доступного датчика CPU. После подключения выключите и включите модуль.",
                                                 "No CPU sensor available. Toggle the module after connecting a sensor.")
                    : monitor.feed?.degrees == null ? Prefs.tr("Ожидание данных…", "Waiting for data…")
                    : Prefs.tr("Температура процессора по данным Linux.", "Processor temperature reported by Linux.")
            }
        }
    }
}
