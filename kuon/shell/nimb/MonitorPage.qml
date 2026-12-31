pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

Item {
    id: pane
    required property string outputName
    readonly property var runtime: Extensions.live[Ui.nimbDetail]

    Action {
        id: back
        x: 12; y: 8
        label: Prefs.tr("‹  Нимб", "‹  Nimb")
        ink: Theme.rose
        onClicked: Ui.nimbDetail = ""
    }
    Action {
        anchors { right: parent.right; rightMargin: 12; top: back.top }
        icon: "settings"
        label: pane.runtime?.settingsRoute === "network" ? Prefs.tr("Настройки сети", "Network settings")
                                                        : Prefs.tr("Плагины", "Plugins")
        onClicked: Ui.settings(pane.runtime?.settingsRoute || "plugins", pane.outputName)
    }
    PageScroll {
        id: scroll
        anchors { top: back.bottom; topMargin: 5; left: parent.left; leftMargin: 16
                  right: parent.right; rightMargin: 13; bottom: parent.bottom; bottomMargin: 10 }
        contentHeight: info.height
        Loader {
            id: info
            width: scroll.width - 6
            sourceComponent: pane.runtime?.details ?? null
            onLoaded: { scroll.contentY = 0; back.forceActiveFocus(); }
        }
    }
    ScrollMark { view: scroll; anchors { top: scroll.top; bottom: scroll.bottom; right: scroll.right } }
    NumberAnimation on opacity {
        from: .15; to: 1; duration: Prefs.duration; easing.type: Easing.OutCubic
    }
}
