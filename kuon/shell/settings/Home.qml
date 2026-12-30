pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: home
    property int viewportHeight: 0
    readonly property bool dense: width < 720 || viewportHeight < 535
    readonly property bool shortPage: viewportHeight < 410
    // The largest menu size on a 150% output leaves about 260 logical pixels.
    readonly property bool tiny: viewportHeight < 322
    readonly property int inset: tiny ? 7 : dense ? 10 : 16
    spacing: tiny ? 6 : dense ? 8 : 14

    Row {
        width: parent.width; spacing: home.spacing
        Hit {
            id: scene
            width: Math.floor((parent.width - parent.spacing) * 0.45)
            height: themeCard.height
            description: Prefs.tr("Изменить обои", "Change wallpaper")
            border.color: activeFocus || hovered ? Theme.rose : Theme.line
            onClicked: Ui.settings("wallpaper")
            Wallpaper {
                anchors.fill: parent; anchors.margins: 3
                choice: Prefs.wallpaper; small: true
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: 3
                gradient: Gradient {
                    GradientStop { position: 0.25; color: "transparent" }
                    GradientStop { position: 1; color: "#f00c0a0f" }
                }
            }
            Column {
                anchors { bottom: parent.bottom; left: parent.left; margins: home.inset + 4 }
                spacing: 5
                Meta {
                    text: "BLACK ARCHIVE"
                    color: Theme.rose; font.pixelSize: 10; font.letterSpacing: 2
                }
                Label {
                    font.pixelSize: home.dense ? 17 : 21; font.weight: Font.DemiBold
                    color: Theme.ivory; text: scene.description
                }
            }
            Icon {
                anchors { right: parent.right; bottom: parent.bottom; margins: home.inset + 6 }
                name: "arrow"; ink: scene.hovered ? Theme.rose : Theme.ivory
            }
        }
        Card {
            id: themeCard
            width: parent.width - scene.width - parent.spacing
            height: controls.height + 2 * home.inset
            Column {
                id: controls
                x: home.inset; y: x; width: parent.width - 2 * x
                spacing: home.tiny ? 4 : home.dense ? 7 : 12
                Item {
                    width: parent.width; height: 20
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Prefs.tr("Акцент", "Accent")
                        font.pixelSize: 15; font.weight: Font.DemiBold
                    }
                    Meta {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        color: Theme.rose
                        text: ({rose:Prefs.tr("Пыльная роза", "Dusty rose"), wine:Prefs.tr("Кармин", "Carmine"),
                                iris:Prefs.tr("Ирис", "Iris")})[Prefs.desktop.accent] || ""
                    }
                }
                Accents { dense: true }
                AccessibleSize { title: home.shortPage ? "" : Prefs.tr("Размер интерфейса", "Interface size") }
            }
        }
    }

    Heading {
        visible: !home.tiny
        width: parent.width; height: home.shortPage ? 25 : 32
        text: Prefs.tr("Быстрый доступ", "Quick access")
    }
    Grid {
        id: shortcuts
        width: parent.width
        columns: 2
        spacing: home.tiny ? 4 : home.dense ? 6 : 10
        component Link: Hit {
            id: link
            required property string route
            required property string glyph
            required property string title
            required property string value
            width: Math.floor((shortcuts.width - shortcuts.spacing) / 2)
            height: home.tiny ? 29 : home.shortPage ? 34 : home.dense ? 45 : 62
            description: title + " · " + value
            idle: Theme.card
            border.color: activeFocus ? Theme.rose : hovered ? Theme.dim : Theme.edge
            onClicked: Ui.settings(route)
            Icon {
                anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: home.inset }
                name: link.glyph; size: home.dense ? 18 : 21; ink: Theme.rose
            }
            Column {
                anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: home.dense ? 39 : 53; right: arrow.left; rightMargin: 6 }
                spacing: home.dense ? 1 : 3
                Label {
                    width: parent.width
                    text: link.title; color: Theme.ivory
                    font.weight: Font.DemiBold; font.pixelSize: home.dense ? 13 : 15
                }
                Label {
                    width: parent.width
                    visible: !home.shortPage
                    text: link.value; color: Theme.muted; font.pixelSize: 12
                }
            }
            Icon {
                id: arrow
                anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: home.inset }
                name: "chevron"; rotation: 90; size: 13
                ink: link.hovered || link.activeFocus ? Theme.rose : Theme.muted
            }
        }
        Link {
            route: "panel"; glyph: "panel"; title: Prefs.tr("Панель задач", "Taskbar")
            value: Theme.panelHeight + " px  ·  " + (Prefs.desktop.twelveHour ? Prefs.tr("12 часов", "12-hour") : Prefs.tr("24 часа", "24-hour"))
        }
        Link {
            route: "start"; glyph: "grid"; title: Prefs.tr("Пуск", "Start")
            value: !Prefs.compactStart ? Prefs.tr("Расширенное меню", "Expanded menu")
                : Prefs.desktop.listStart ? Prefs.tr("Список приложений", "Application list") : Prefs.tr("Быстрые действия", "Quick actions")
        }
        Link {
            route: "layout"; glyph: "window"; title: Prefs.tr("Окна и столы", "Windows & workspaces")
            value: Prefs.tr("Отступы ", "Gaps ") + Prefs.desktop.gaps + " px  ·  " + Prefs.tr("Рамка ", "Ring ") + Prefs.desktop.ring + " px"
        }
        Link {
            route: "motion"; glyph: "motion"; title: Prefs.tr("Анимации", "Motion")
            value: "KUON " + (Prefs.motion ? Prefs.desktop.uiSpeed + "%" : Prefs.tr("выкл", "off"))
                + "  ·  Niri " + (Prefs.desktop.windowMotion ? Prefs.desktop.windowSpeed + "%" : Prefs.tr("выкл", "off"))
        }
        Link {
            route: "pointer"; glyph: "mouse"; title: Prefs.tr("Мышь и тачпад", "Mouse & touchpad")
            value: Prefs.tr("Скорость мыши ", "Pointer speed ") + (Prefs.personal.mouse?.speed ?? 0)
        }
        Link {
            route: "cursors"; glyph: "pointer"; title: Prefs.tr("Курсор", "Cursor")
            value: Prefs.personal.cursor ? Prefs.personal.cursor.theme + "  ·  " + Prefs.personal.cursor.size + " px"
                : Prefs.tr("Системная тема", "System theme")
        }
        Link {
            route: "audio"; glyph: Media.muted ? "mute" : "sound"; title: Prefs.tr("Звук", "Sound")
            value: !Media.audio ? Prefs.tr("Выход недоступен", "No output available")
                : Media.muted ? Prefs.tr("Звук выключен", "Muted") : Prefs.tr("Громкость ", "Volume ") + Media.volume + "%"
        }
        Link {
            route: "bindings"; glyph: "keyboard"; title: Prefs.tr("Сочетания клавиш", "Keyboard shortcuts")
            value: Prefs.settingsShortcut + "  ·  " + Prefs.tr("Настройки", "Settings")
        }
    }
}
