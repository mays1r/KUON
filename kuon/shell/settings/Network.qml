pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    spacing: 12
    readonly property var devices: backend.snapshot.devices || []
    readonly property var wireless: devices.filter(d => d.wifi)
    readonly property var wired: devices.filter(d => !d.wifi)
    property string selected: ""
    readonly property var wifi: wireless.find(d => d.path === selected) || wireless[0] || null
    readonly property bool radio: !!backend.snapshot.wireless && !!backend.snapshot.hardware
    readonly property var networks: wifi?.networks || []
    property string join: ""
    readonly property var target: networks.find(n => n.path === join)
    onTargetChanged: if (join && !target) clear()
    onRadioChanged: if (!radio) clear()

    function clear() {
        password.text = "";
        join = "";
    }
    function submit() {
        if (!target || !password.text || backend.busy) return;
        backend.send({action:"connect", device:wifi.path, ap:join, secret:password.text});
        clear();
    }
    function choose(row) {
        clear();
        if (row.active) backend.send({action:"disconnect", device:wifi.path});
        else if (row.known || row.security === "open")
            backend.send({action:"connect", device:wifi.path, ap:row.path});
        else {
            join = row.path;
            password.begin();
        }
    }
    Hardware { id: backend; domain: "network" }
    Heading {
        width: parent.width
        text: Prefs.tr("Подключение", "Connection")
        hint: backend.busy ? "…" : "NM"
    }
    Note {
        color: Theme.ivory; font.pixelSize: 15
        text: SystemInfo.connection
    }
    Note {
        visible: !!text; color: Theme.rose
        text: backend.error || (!backend.active ? Prefs.tr("NetworkManager недоступен.", "NetworkManager unavailable.")
            : !backend.snapshot.enabled ? Prefs.tr("Сеть отключена в NetworkManager.", "Networking is disabled by NetworkManager.") : "")
    }
    Repeater {
        model: page.wired.length
        Column {
            required property int index
            readonly property var dev: page.wired[index]
            width: parent.width; spacing: 5
            Heading { width: parent.width; text: "Ethernet"; hint: parent.dev?.name || "" }
            Note {
                text: !parent.dev?.managed ? Prefs.tr("Не управляется NetworkManager", "Unmanaged device")
                    : parent.dev?.pending ? Prefs.tr("Подключение…", "Connecting…")
                    : parent.dev?.connected ? Prefs.tr("Подключено  ", "Connected  ") + parent.dev.ip
                    : parent.dev?.link ? Prefs.tr("Кабель подключён", "Cable connected") : Prefs.tr("Нет кабеля", "No cable")
            }
            Action {
                visible: !!parent.dev?.managed
                enabled: !backend.busy && !!backend.snapshot.enabled && !!parent.dev?.link && !parent.dev?.pending
                icon: "ethernet"; idle: Theme.raised
                label: parent.dev?.connected ? Prefs.tr("Отключить", "Disconnect") : Prefs.tr("Подключить", "Connect")
                onClicked: backend.send({action:parent.dev.connected ? "disconnect" : "connect", device:parent.dev.path})
            }
        }
    }
    Note {
        visible: backend.active && !page.wifi
        text: Prefs.tr("Нет адаптера Wi-Fi.", "No Wi-Fi adapter.")
    }
    Column {
        width: parent.width; spacing: 9; visible: !!page.wifi
        Heading { width: parent.width; text: "Wi-Fi"; hint: page.wifi?.name || "" }
        Choice {
            visible: values.length > 1
            current: page.wifi?.path
            values: page.wireless.map(d => d.path)
            labels: page.wireless.map(d => d.name)
            onPicked: value => { page.clear(); page.selected = value; }
        }
        Toggle {
            width: parent.width; title: Prefs.tr("Беспроводная связь", "Wireless radio")
            checked: page.radio
            enabled: !!backend.snapshot.enabled && !!backend.snapshot.hardware && !backend.busy
            onClicked: backend.send({action:"radio", value:!checked})
        }
        Note {
            visible: !!text
            text: !backend.snapshot.hardware ? Prefs.tr("Радиомодуль заблокирован.", "Wireless radio is blocked.")
                : !page.wifi?.managed ? Prefs.tr("Адаптер не управляется NetworkManager.", "Adapter not managed by NetworkManager.")
                : page.wifi?.pending ? Prefs.tr("Подключение…", "Connecting…") : (page.wifi?.ip || "")
        }
        Action {
            visible: page.radio && !!page.wifi?.managed
            enabled: !backend.busy
            icon: "update"; label: Prefs.tr("Обновить список", "Refresh networks")
            onClicked: backend.send({action:"scan", device:page.wifi.path})
        }
        Column {
            spacing: 7; width: parent.width
            visible: !!page.join && !!page.target
            Note {
                color: Theme.ivory
                text: Prefs.tr("Подключение к ", "Join ") + (page.target?.ssid || "")
            }
            Field {
                id: password
                width: parent.width; secret: true
                hint: Prefs.tr("Пароль Wi-Fi", "Wi-Fi password")
                onAccept: page.submit()
                onDismissed: page.clear()
            }
            Note { text: Prefs.tr("Временное подключение. Пароль не сохраняется.", "Temporary connection. Password is not saved.") }
            Row {
                spacing: 6
                Action {
                    label: Prefs.tr("Подключить", "Connect"); idle: Theme.shadow
                    enabled: !!password.text && !backend.busy
                    onClicked: page.submit()
                }
                Action { label: Prefs.tr("Отмена", "Cancel"); onClicked: page.clear() }
            }
        }
        Note {
            visible: page.radio && !page.networks.length
            text: Prefs.tr("Сетей пока нет. Обновите список.", "No networks yet. Try refreshing.")
        }
        Repeater {
            model: page.radio ? page.networks.length : 0
            Hit {
                id: access
                required property int index
                readonly property var network: page.networks[index]
                readonly property bool external: network?.security === "agent" && !network?.known && !network?.active
                width: parent.width
                height: Math.max(57, names.height + 16)
                enabled: !external && !backend.busy && !!page.wifi?.managed && !page.wifi.pending
                selected: !!network?.active
                idle: Theme.layer
                description: (network?.ssid || "") + " " + details.text
                onClicked: page.choose(network)
                Column {
                    id: names
                    x: 13; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 28
                    spacing: 4
                    Note {
                        text: (access.network?.ssid || "") + "   ·   " + (access.network?.signal ?? 0) + "%"
                        color: access.selected ? Theme.rose : Theme.ivory
                    }
                    Note {
                        id: details
                        font.pixelSize: 12
                        text: access.external ? Prefs.tr("Нужен системный профиль сети", "A system network profile is required")
                            : access.selected ? Prefs.tr("Подключено · Отключить", "Connected · Disconnect")
                            : (access.network?.known ? Prefs.tr("Сохранено", "Saved")
                            : access.network?.security === "open" ? Prefs.tr("Открытая сеть", "Open network")
                            : access.network?.security === "sae" ? "WPA3" : "WPA-PSK") + Prefs.tr(" · Подключить", " · Connect")
                    }
                }
            }
        }
    }
}
