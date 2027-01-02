pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: page
    readonly property var wall: Prefs.wallSpec(Ui.output)
    spacing: 16
    Heading { width: parent.width; text: Prefs.tr("Режим меню", "Start layout"); hint: Prefs.mod + "+A" }
    Row {
        width: parent.width; spacing: 12
        Repeater {
            model: ["compact", "expanded"]
            Hit {
                id: tile
                required property string modelData
                readonly property bool small: modelData === "compact"
                selected: Prefs.desktop.start === modelData
                description: small ? Prefs.tr("Компактный", "Compact") : Prefs.tr("Расширенный", "Expanded")
                width: Math.floor((page.width - 12) / 2); height: 222
                border.color: activeFocus ? Theme.rose : selected ? Theme.tint : Theme.edge
                idle: Theme.layer
                onClicked: Personal.request("start", modelData)
                Wallpaper {
                    x: 8; y: 8; width: parent.width - 16; height: 164
                    choice: page.wall.image; fit: page.wall.fit; dim: page.wall.dim; small: true
                    Rectangle {
                        x: 9; y: 24; height: 126
                        width: Math.round(parent.width * (tile.small ? (Prefs.desktop.listStart ? .52 : .34) : .84))
                        color: Theme.layer; border.color: Theme.line; radius: 2
                        Rectangle { width: parent.width; height: 1; color: Theme.rose }
                        Rectangle { x: 6; y: 7; width: parent.width - 12; height: tile.small ? 10 : 28; color: Theme.selected }
                        Column {
                            x: 6; y: tile.small ? 26 : 43; spacing: 5; width: tile.small ? parent.width - 12 : parent.width * .55
                            Repeater {
                                model: tile.small ? 7 : 5
                                Row {
                                    width: parent.width; spacing: 4
                                    Rectangle { width: 6; height: 6; color: Theme.tint }
                                    Rectangle { y: 2; width: parent.width * .66; height: 2; color: Theme.muted }
                                }
                            }
                        }
                        Rectangle { visible: !tile.small; x: parent.width * .6; y: 43; width: parent.width * .35; height: 70; color: Theme.raised }
                        Rectangle { x: 6; y: 109; width: parent.width * .5; height: 8; color: Theme.hover }
                    }
                }
                Label { x: 13; y: 185; text: tile.description; font.weight: Font.Medium }
                Icon { visible: tile.selected; name: "check"; x: parent.width - 34; y: 185; ink: Theme.rose }
            }
        }
    }
    Toggle {
        width: parent.width
        visible: Prefs.compactStart
        title: Prefs.tr("Сразу открывать список приложений", "Open the application list first")
        checked: !!Prefs.desktop.listStart
        onClicked: Personal.request("listStart", !checked)
    }
    Note {
        text: (WinKey.available && !Prefs.preview ? Prefs.tr("Одиночный Win или ", "Tap Win or ") : "")
            + Prefs.mod + Prefs.tr("+A открывает Пуск. Поиск — ", "+A opens Start. Search with ") + Prefs.mod + "+Space."
    }
    Action {
        idle: Theme.raised; icon: "grid"; label: Prefs.tr("Открыть Пуск", "Open Start")
        onClicked: Ui.open("start", Ui.output)
    }
}
