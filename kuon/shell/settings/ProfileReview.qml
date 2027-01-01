pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"
import "ProfileFields.js" as Fields

Column {
    id: root
    required property var review
    property bool expanded: false
    readonly property var values: review.values
    readonly property bool sending: review.remote === "push"
    readonly property var names: ({
        appearance: Prefs.tr("Оформление", "Appearance"), panel: Prefs.tr("Панель", "Panel"),
        bindings: Prefs.tr("Сочетания", "Shortcuts"), layout: Prefs.tr("Окна", "Windows"),
        motion: Prefs.tr("Анимации", "Motion"), language: Prefs.tr("Язык", "Language"),
        interface: Prefs.tr("Интерфейс", "Interface"), plugins: Prefs.tr("Плагины", "Plugins"),
        wallpaper: Prefs.tr("Обои", "Wallpaper"), local: Prefs.tr("Локальные параметры", "Local settings")
    })
    spacing: 9
    Note {
        color: Theme.rose
        font.weight: Font.DemiBold
        text: root.sending && !root.review.sha ? Prefs.tr("Первая отправка в этот репозиторий", "First save to this repository")
            : !root.review.changes.length ? Prefs.tr("В настройках нет различий", "No differences in settings")
            : Prefs.tr("Изменятся  ·  ", "Changes  ·  ") + root.review.changes.map(k => root.names[k]).join(", ")
    }
    Rectangle {
        color: Theme.layer; border.color: Theme.line
        width: parent.width; height: body.height + 20; radius: 3; topRightRadius: 9
        Column {
            id: body
            x: 12; y: 10; width: parent.width - 24; spacing: 6
            Note {
                color: Theme.ivory
                text: root.values.language.toUpperCase() + "   /   " + root.values.accent.toUpperCase() + "   /   "
                    + Prefs.tr("Панель ", "Panel ") + root.values.height + " px   /   "
                    + Prefs.tr("Анимации ", "Motion ") + (root.values.animations ? Prefs.tr("вкл", "on") : Prefs.tr("выкл", "off"))
            }
            Note {
                text: Prefs.tr("Браузер, терминал, Нимб   ", "Browser, terminal, Nimb   ")
                    + root.values.bindings.map(k => "Win+" + k).join("  /  ")
            }
            Note {
                text: Prefs.tr("Активные плагины   ", "Active plugins   ") + (root.values.plugins.join(", ") || "—")
                    + "    ·    " + Prefs.tr("Обои   ", "Wallpaper   ")
                    + (root.values.wallpaper === "custom" ? Prefs.tr("свой файл", "custom image")
                        : root.values.wallpaper ? Fields.display("wallpaper", root.values.wallpaper, Prefs.ru) : Prefs.tr("не включены", "excluded"))
            }
        }
    }
    Action {
        visible: !!root.review.differences.length
        width: parent.width; height: 34; idle: Theme.raised
        icon: root.expanded ? "chevron" : "arrow"
        label: root.expanded ? Prefs.tr("Свернуть список", "Hide details")
            : root.sending && !root.review.sha ? Prefs.tr("Показать все параметры", "Show all settings")
            : Prefs.tr("Показать изменения", "Show changes")
        hint: String(root.review.differences.length)
        onClicked: root.expanded = !root.expanded
    }
    Repeater {
        model: root.expanded ? root.review.differences : []
        Row {
            id: row
            required property var modelData
            width: root.width; spacing: 8
            Note {
                width: (parent.width - 8) * .44
                text: Fields.label(row.modelData[0], Prefs.ru)
            }
            Note {
                width: (parent.width - 8) * .56
                color: Theme.ivory
                horizontalAlignment: Text.AlignRight
                text: (root.sending && !root.review.sha ? "" : Fields.display(row.modelData[0], row.modelData[1], Prefs.ru) + "   →   ")
                    + Fields.display(row.modelData[0], row.modelData[2], Prefs.ru)
            }
        }
    }
}
