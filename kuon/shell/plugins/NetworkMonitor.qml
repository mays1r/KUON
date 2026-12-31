pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../services"
import "../theme"
import "Samples.js" as Samples

Plugin {
    id: monitor
    api: 1
    pluginId: "network"
    feeds: ["network"]
    settingsRoute: "network"
    normalWidth: 192
    compactWidth: 96
    readonly property var link: samples?.network?.counters
    readonly property bool bits: options.units === "bits"
    readonly property string download: rate(link?.down)
    readonly property string upload: rate(link?.up)
    description: Prefs.tr("Приём ", "Download ") + download + Prefs.tr(" · Передача ", " · Upload ") + upload

    function rate(value) {
        if (value == null) return "—";
        if (bits) return Samples.amount(value * 8, Prefs.ru
            ? [" бит/с", " кбит/с", " Мбит/с", " Гбит/с", " Тбит/с"]
            : [" bps", " kbps", " Mbps", " Gbps", " Tbps"]);
        return Samples.amount(value, Prefs.ru
            ? [" Б/с", " кБ/с", " МБ/с", " ГБ/с", " ТБ/с"]
            : [" B/s", " kB/s", " MB/s", " GB/s", " TB/s"]);
    }
    function volume(value) {
        return Samples.amount(value, Prefs.ru
            ? [" Б", " кБ", " МБ", " ГБ", " ТБ", " ПБ"]
            : [" B", " kB", " MB", " GB", " TB", " PB"]);
    }

    widget: Component {
        Readout {
            firstLabel: "↓"; firstValue: monitor.download
            secondLabel: "↑"; secondValue: monitor.upload
        }
    }
    island: Component {
        Summary {
            first: Prefs.tr("↓ Приём", "↓ Down"); second: Prefs.tr("↑ Передача", "↑ Up")
            primary: monitor.download; secondary: monitor.upload
        }
    }
    details: Component {
        Column {
            id: page
            spacing: 12
            Heading {
                width: parent.width
                text: Prefs.tr("Сетевой монитор", "Network Monitor")
                hint: monitor.options.interval + Prefs.tr(" с", " s")
            }
            component Direction: Card {
                id: tile
                required property string title
                required property string rate
                width: (page.width - 8) / 2; height: 78
                color: Theme.layer
                Label {
                    x: 12; y: 10; width: parent.width - 20
                    color: Theme.muted; font.pixelSize: 13
                    text: tile.title
                }
                Meta {
                    x: 12; y: 35; width: parent.width - 19
                    color: Theme.ivory; font.pixelSize: tile.width < 149 ? 16 : 19
                    font.weight: Font.DemiBold
                    text: tile.rate
                }
            }
            Row {
                width: parent.width; spacing: 8
                Direction {
                    title: Prefs.tr("↓  Приём", "↓  Download")
                    rate: monitor.download; accent: Theme.rose
                }
                Direction {
                    title: Prefs.tr("↑  Передача", "↑  Upload")
                    rate: monitor.upload; accent: Theme.dim
                }
            }
            Row {
                spacing: 8; width: parent.width
                Icon { name: "traffic"; size: 18; ink: Theme.rose }
                Label {
                    width: parent.width - 26
                    text: !monitor.link ? Prefs.tr("Нет активного интерфейса", "No active interface")
                         : monitor.link.name + (SystemInfo.network?.name === monitor.link.name
                           ? "  ·  " + SystemInfo.connection : "")
                    font.weight: Font.DemiBold
                }
            }
            Note {
                text: !monitor.link ? Prefs.tr("Проверьте подключение в настройках сети.", "Check your connection in Network settings.")
                    : monitor.link.down == null ? Prefs.tr("Ожидаем второй замер…", "Waiting for the next sample…")
                    : Prefs.tr("Счётчики интерфейса", "Interface totals") + "   ↓ " + monitor.volume(monitor.link.rx)
                      + "   ↑ " + monitor.volume(monitor.link.tx)
            }
        }
    }
}
