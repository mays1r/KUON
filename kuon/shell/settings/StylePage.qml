pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    spacing: 15
    Heading { width: parent.width; text: Prefs.tr("Акцент", "Accent"); hint: "BLACK ARCHIVE" }
    Row {
        spacing: 6; width: parent.width
        Repeater {
            model: ["rose", "wine", "iris"]
            Hit {
                id: option
                required property int index
                required property string modelData
                width: Math.floor((parent.width - 12) / 3); height: 73
                description: Prefs.ru ? ["Пыльная роза", "Кармин", "Ирис"][index]
                                      : ["Dusty rose", "Carmine", "Iris"][index]
                selected: Prefs.desktop.accent === modelData
                idle: Theme.layer
                border.color: activeFocus ? Theme.rose : selected ? Theme.tint : Theme.edge
                onClicked: Personal.request("accent", modelData)
                Rectangle {
                    x: 10; y: 10; width: parent.width - 20; height: 25; radius: 2; topRightRadius: 8
                    color: ["#b55b79", "#c35268", "#a982b8"][option.index]
                    Icon {
                        visible: option.selected; name: "check"; ink: Theme.bg
                        anchors.centerIn: parent
                    }
                }
                Label {
                    anchors { bottom: parent.bottom; bottomMargin: 11; horizontalCenter: parent.horizontalCenter }
                    font.pixelSize: 12; text: option.description
                }
            }
        }
    }
    AccessibleSize {}
    Heading { width: parent.width; text: Prefs.tr("Панель задач", "Taskbar") }
    Toggle {
        width: parent.width; title: Prefs.tr("Компактная панель", "Compact taskbar")
        checked: Prefs.compactPanel
        onClicked: Personal.request("compactPanel", !checked)
    }
    Toggle {
        width: parent.width; title: Prefs.tr("Подписи окон при наличии места", "Window titles when space permits")
        checked: Prefs.desktop.labels
        onClicked: Personal.request("labels", !checked)
    }
}
