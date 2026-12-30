pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 12
    Hardware { id: backend; domain: "bluetooth" }
    readonly property bool present: backend.active && !!backend.snapshot.adapter
    readonly property var devices: backend.snapshot.devices || []
    Heading { width: parent.width; text: "Bluetooth"; hint: "BLUEZ" }
    Note {
        text: backend.error || (!backend.active ? Prefs.tr("Служба BlueZ недоступна.", "BlueZ is unavailable.")
            : !page.present ? Prefs.tr("Bluetooth-адаптер не найден.", "No Bluetooth adapter detected.")
            : backend.snapshot.name || "")
        color: backend.error ? Theme.rose : Theme.ivory
    }
    Toggle {
        visible: page.present
        width: parent.width; title: Prefs.tr("Адаптер", "Adapter")
        checked: !!backend.snapshot.enabled; enabled: !backend.busy
        onClicked: backend.send({action:"power", value:!checked})
    }
    Action {
        visible: page.present && !!backend.snapshot.enabled; enabled: !backend.busy
        width: parent.width; icon: backend.snapshot.owned ? "close" : "search"; idle: Theme.raised
        label: backend.snapshot.owned ? Prefs.tr("Остановить поиск", "Stop discovery") : Prefs.tr("Найти устройства", "Find devices")
        hint: "25 s"
        onClicked: backend.send({action:"discover"})
    }
    Note {
        visible: !!text
        text: backend.busy ? Prefs.tr("Ожидание BlueZ и системного агента…", "Waiting for BlueZ and the system agent…")
            : backend.snapshot.scanning ? Prefs.tr("Идёт поиск устройств…", "Discovering devices…")
            : backend.snapshot.enabled && !page.devices.length ? Prefs.tr("Пока нет устройств.", "No devices yet.") : ""
    }
    Repeater {
        model: backend.snapshot.enabled ? page.devices.length : 0
        Column {
            id: row
            required property int index
            readonly property var device: page.devices[index]
            width: parent.width; spacing: 6
            Rectangle { width: parent.width; height: 1; color: Theme.line }
            Note {
                text: row.device?.name || "—"; font.pixelSize: 15
                color: row.device?.connected ? Theme.rose : Theme.ivory
            }
            Note {
                text: row.device?.blocked ? Prefs.tr("Заблокировано", "Blocked")
                    : row.device?.connected ? Prefs.tr("Подключено", "Connected")
                    : row.device?.paired ? Prefs.tr("Сопряжено", "Paired")
                    : Prefs.tr("Для сопряжения нужен агент BlueZ", "Pairing may require a BlueZ agent")
            }
            Action {
                visible: !row.device?.blocked
                enabled: !backend.busy
                icon: "bluetooth"; idle: Theme.raised
                label: row.device?.connected ? Prefs.tr("Отключить", "Disconnect")
                    : row.device?.paired ? Prefs.tr("Подключить", "Connect") : Prefs.tr("Сопряжение", "Pair")
                onClicked: backend.send({action:row.device.connected ? "disconnect" : row.device.paired ? "connect" : "pair",
                                         device:row.device.path})
            }
        }
    }
}
