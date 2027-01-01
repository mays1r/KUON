pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Item {
    id: page
    implicitHeight: 482
    Component.onCompleted: SystemInfo.refresh()
    readonly property var info: SystemInfo.machine
    readonly property var rows: [
        [Prefs.tr("Версия", "Version"), "KUON " + Prefs.version + "  /  BLACK ARCHIVE"],
        [Prefs.tr("Система", "System"), info.distro],
        [Prefs.tr("Ядро", "Kernel"), info.kernel],
        [Prefs.tr("Окружение", "Desktop"), "Niri " + Prefs.versions.NIRI + " · Quickshell " + Prefs.versions.QS],
        [Prefs.tr("Устройство", "Device"), info.model],
        [Prefs.tr("Процессор", "Processor"), info.cpu],
        [Prefs.tr("Графика", "Graphics"), info.gpu || Prefs.tr("Нет данных DRM", "DRM not reported")],
        [Prefs.tr("Память", "Memory"), info.memory ? (info.memory / 1048576).toFixed(1) + " GiB" : ""],
        [Prefs.tr("Свободно", "Free space"), info.homeFree ? (info.homeFree / 1073741824).toFixed(1) + " GiB  /  ~" : ""]
    ].filter(pair => !!pair[1])
    Heading {
        id: heading
        width: parent.width
        text: Prefs.tr("О системе", "About")
        hint: "Wayland"
    }

    Action {
        id: backups
        anchors { top: heading.bottom; topMargin: 10 }
        width: parent.width; height: 44; idle: Theme.raised
        icon: "archive"; label: Prefs.tr("Профиль и резервные копии", "Profile & backups")
        hint: "ZIP  /  GitHub  →"
        onClicked: Ui.settings("backups", Ui.output)
    }
    ListView {
        id: list
        anchors { top: backups.bottom; topMargin: 12; left: parent.left; right: parent.right; rightMargin: 10; bottom: parent.bottom }
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: page.rows
        delegate: Item {
            id: detail
            required property var modelData
            width: list.width
            height: Math.max(36, value.implicitHeight + 14)
            Label {
                x: 4; width: 112
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 13
                color: Theme.muted
                text: detail.modelData[0]
            }
            Label {
                id: value
                x: 120; width: parent.width - 120
                anchors.verticalCenter: parent.verticalCenter
                wrapMode: Text.Wrap
                font.pixelSize: 13
                text: detail.modelData[1]
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.edge }
        }
    }
    ScrollMark {
        anchors { top: list.top; bottom: list.bottom; right: parent.right }
        view: list
    }
}
