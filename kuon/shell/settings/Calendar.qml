pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../theme"
import "../services"
import "../components"

Column {
    id: page
    spacing: 10
    Component.onCompleted: SystemInfo.refreshFeatures()
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date today: clock.date
    property int offset: 0
    readonly property date first: new Date(today.getFullYear(), today.getMonth() + offset, 1, 12)
    readonly property int leading: (first.getDay() + 6) % 7
    readonly property int days: new Date(first.getFullYear(), first.getMonth() + 1, 0, 12).getDate()
    readonly property var locale: Qt.locale(Prefs.ru ? "ru_RU" : "en_GB")
    Heading {
        width: parent.width
        text: page.today.toLocaleDateString(page.locale, "ddd, d MMM yyyy")
        hint: Qt.formatDateTime(page.today, "HH:mm")
    }
    Item {
        width: parent.width; height: 35
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: page.locale.standaloneMonthName(page.first.getMonth()) + "  " + page.first.getFullYear()
            font.weight: Font.DemiBold; font.pixelSize: 16
        }
        Row {
            anchors.right: parent.right; spacing: 4
            Action {
                icon: "chevron"; rotation: -90; description: Prefs.tr("Предыдущий месяц", "Previous month")
                onClicked: page.offset--
            }
            Action {
                icon: "chevron"; rotation: 90; description: Prefs.tr("Следующий месяц", "Next month")
                onClicked: page.offset++
            }
        }
    }
    Grid {
        columns: 7; width: parent.width
        Repeater {
            model: Prefs.ru ? ["ПН","ВТ","СР","ЧТ","ПТ","СБ","ВС"] : ["MO","TU","WE","TH","FR","SA","SU"]
            Meta {
                required property string modelData
                width: Math.floor(page.width / 7); height: 25
                text: modelData; horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 11; color: Theme.muted
            }
        }
        Repeater {
            model: Math.ceil((page.days + page.leading) / 7) * 7
            Item {
                id: cell
                required property int index
                readonly property int number: index - page.leading + 1
                readonly property bool today: !page.offset && number === page.today.getDate()
                width: Math.floor(page.width / 7); height: Ui.popup ? 30 : 38
                Rectangle {
                    width: parent.height; height: width; radius: 3; topRightRadius: 8
                    anchors.centerIn: parent
                    visible: cell.today; color: Theme.shadow; border.color: Theme.tint
                }
                Label {
                    anchors.centerIn: parent
                    text: cell.number > 0 && cell.number <= page.days ? String(cell.number) : ""
                    color: cell.today ? Theme.glow : cell.index % 7 >= 5 ? Theme.rose : Theme.text
                    font.weight: cell.today ? Font.Bold : Font.Normal
                }
            }
        }
    }
    Action {
        visible: !!page.offset
        icon: "clock"; label: Prefs.tr("Сегодня", "Today")
        onClicked: page.offset = 0
    }
    Loader {
        active: !Ui.popup && SystemInfo.inbox
        width: parent.width
        source: "Inbox.qml"
    }
    Keys.onLeftPressed: offset--
    Keys.onRightPressed: offset++
}
