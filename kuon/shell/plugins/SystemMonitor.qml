pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../services"
import "../theme"

Plugin {
    id: monitor
    api: 1
    pluginId: "system"
    feeds: ["system"]
    normalWidth: options.memory === "used" ? 172 : 148
    compactWidth: options.memory === "used" ? 98 : 88
    readonly property var host: samples?.system
    readonly property var ram: host?.memory
    readonly property string cpuText: percent(host?.cpu?.percent)
    readonly property string memoryText: options.memory === "used" ? gib(ram?.used) : percent(ram?.percent)
    description: "CPU " + cpuText + " · RAM " + memoryText

    function percent(value) { return value == null ? "—" : value + "%"; }
    function gib(value) {
        if (value == null) return "—";
        const n = value / 1048576;
        return n.toFixed(n >= 100 ? 0 : 1) + Prefs.tr(" ГиБ", " GiB");
    }

    widget: Component {
        Readout {
            firstSpan: 72
            firstLabel: "CPU"; firstValue: monitor.cpuText
            secondLabel: "RAM"; secondValue: monitor.memoryText
        }
    }
    island: Component {
        Summary {
            first: "CPU"; second: "RAM"
            primary: monitor.cpuText; secondary: monitor.memoryText
            firstFill: monitor.host?.cpu?.percent ?? 0
            secondFill: monitor.ram?.percent ?? 0
        }
    }
    details: Component {
        Column {
            id: page
            spacing: 12
            Heading {
                width: parent.width
                text: Prefs.tr("Системный монитор", "System Monitor")
                hint: monitor.options.interval + Prefs.tr(" с", " s")
            }
            component Meter: Column {
                id: meter
                required property string title
                required property string note
                required property var value
                width: page.width
                spacing: 7
                Item {
                    width: parent.width; height: 29
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: meter.title; font.pixelSize: 15; font.weight: Font.DemiBold
                    }
                    Meta {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        font.pixelSize: 19; color: Theme.rose
                        text: monitor.percent(meter.value)
                    }
                }
                Rectangle {
                    width: parent.width; height: 5; color: Theme.edge
                    Rectangle {
                        height: parent.height; color: Theme.rose
                        width: parent.width * (meter.value || 0) / 100
                        Behavior on width { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                    }
                }
                Note { text: meter.note; visible: !!text }
            }
            Meter {
                title: Prefs.tr("Процессор", "Processor")
                value: monitor.host?.cpu?.percent ?? null
                note: SystemInfo.machine.cpu || ""
            }
            Rectangle { width: parent.width; height: 1; color: Theme.line }
            Meter {
                title: Prefs.tr("Оперативная память", "Memory")
                value: monitor.ram?.percent ?? null
                note: !monitor.ram ? Prefs.tr("Нет данных", "Unavailable")
                    : monitor.gib(monitor.ram.used) + Prefs.tr(" из ", " of ") + monitor.gib(monitor.ram.total)
                      + Prefs.tr("  ·  Доступно ", "  ·  Available ") + monitor.gib(monitor.ram.available)
            }
        }
    }
}
