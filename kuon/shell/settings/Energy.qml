pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 13
    readonly property var cell: SystemInfo.battery
    readonly property var labels: ({
        "power-saver": Prefs.tr("Экономия", "Power saver"),
        "balanced": Prefs.tr("Баланс", "Balanced"),
        "performance": Prefs.tr("Производительность", "Performance")
    })
    readonly property var devices: UPower.devices
    readonly property bool line: devices.values.some(d => d.type === UPowerDeviceType.LinePower && d.ready)
    readonly property bool charging: cell?.state === UPowerDeviceState.Charging
    Hardware { id: modes; domain: "power" }
    Heading { width: parent.width; text: Prefs.tr("Питание", "Power"); hint: "UPOWER" }
    Note {
        text: !SystemInfo.hasBattery && !page.line ? Prefs.tr("UPower не сообщает об источниках питания.", "No power source reported by UPower.")
            : UPower.onBattery ? Prefs.tr("Работа от батареи", "On battery")
            : Prefs.tr("Подключено внешнее питание", "External power connected")
        font.pixelSize: 15; color: Theme.ivory
    }
    Row {
        visible: SystemInfo.hasBattery
        width: parent.width; spacing: 14
        Icon { name: "battery"; size: 32; ink: Theme.rose }
        Column {
            width: parent.width - 50; spacing: 8
            Note {
                color: Theme.text
                text: Math.round((page.cell?.percentage ?? 0) * 100) + "%   ·   "
                    + (page.charging ? Prefs.tr("Заряжается", "Charging")
                    : page.cell?.state === UPowerDeviceState.Discharging ? Prefs.tr("Разряжается", "Discharging")
                    : page.cell?.state === UPowerDeviceState.FullyCharged ? Prefs.tr("Заряжено", "Fully charged")
                    : Prefs.tr("Батарея", "Battery"))
            }
            Rail { width: parent.width; height: 6; fraction: page.cell?.percentage ?? 0 }
        }
    }
    Heading { width: parent.width; text: Prefs.tr("Профиль питания", "Power profile") }
    Choice {
        visible: modes.active && values.length > 0
        enabled: !modes.busy
        current: modes.snapshot.current
        values: modes.snapshot.profiles || []
        labels: values.map(s => page.labels[s])
        onPicked: v => modes.send({action:"profile", value:v})
    }
    Note {
        visible: modes.ready && !Prefs.preview && (!modes.active || !modes.snapshot.profiles?.length)
        text: Prefs.tr("Служба power-profiles-daemon не предоставила профили.", "No profiles reported by power-profiles-daemon.")
    }
    Note {
        visible: !!text
        text: modes.error || (modes.snapshot.degraded ? Prefs.tr("Профиль ограничен системой.", "The system is limiting the selected profile.") : "")
        color: Theme.rose
    }
}
