pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Column {
    id: home
    readonly property var wall: Prefs.wallSpec(Ui.output)
    property int viewportHeight: 0
    readonly property bool dense: width < 720 || viewportHeight < 520
    readonly property bool shortPage: viewportHeight < 390
    // A 150% display plus 120% menu zoom can leave only 240 logical
    // pixels for Home. Drop section captions before hiding any action.
    readonly property bool tight: viewportHeight < 302
    readonly property int inset: tight ? 5 : shortPage ? 7 : dense ? 10 : 14
    readonly property int rowSize: tight ? 29 : shortPage ? 34 : dense ? 46 : 57
    spacing: tight ? 5 : shortPage ? 7 : dense ? 10 : 14

    ProfileHeader {
        width: home.width
        height: Math.max(home.tight ? 81 : home.shortPage ? 94 : 128, Math.min(home.dense ? 150 : 188,
            home.viewportHeight - styleCard.height - home.spacing - 10))
    }
    Row {
        width: home.width
        spacing: home.spacing
        Card {
            id: quick
            width: parent.width - styleCard.width - parent.spacing
            height: list.height + 2 * home.inset
            Column {
                id: list
                x: home.inset; y: x
                width: parent.width - 2 * x
                spacing: home.shortPage ? 5 : home.dense ? 7 : 11
                Heading {
                    visible: !home.tight
                    width: parent.width
                    height: home.dense ? 27 : 32
                    text: Prefs.tr("Быстрый доступ", "Quick access")
                    hint: "08"
                }
                Grid {
                    id: shortcuts
                    width: parent.width
                    columns: home.width < 500 ? 1 : 2
                    spacing: home.tight ? 3 : home.shortPage ? 4 : home.dense ? 5 : 8
                    component Link: Hit {
                        id: link
                        required property string route
                        required property string glyph
                        required property string title
                        required property string value
                        readonly property bool hot: hovered || activeFocus
                        width: Math.floor((shortcuts.width + shortcuts.spacing) / shortcuts.columns) - shortcuts.spacing
                        height: home.rowSize
                        description: title + " · " + value
                        idle: Theme.layer
                        border.color: activeFocus ? Theme.rose : hovered ? Theme.dim : Theme.edge
                        onClicked: Ui.settings(route)
                        Icon {
                            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: home.dense ? 9 : 12 }
                            name: link.glyph; size: home.dense ? 17 : 20
                            ink: link.hot ? Theme.glow : Theme.rose
                            scale: link.hot ? 1.13 : 1
                            Behavior on scale { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                        }
                        Column {
                            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: home.dense ? 33 : 44; right: parent.right; rightMargin: arrow.visible ? 24 : 7 }
                            spacing: home.dense ? 1 : 3
                            Label {
                                width: parent.width; text: link.title; color: Theme.ivory
                                font.weight: Font.DemiBold; font.pixelSize: home.dense ? 13 : 14
                                fontSizeMode: Text.HorizontalFit; minimumPixelSize: 11
                            }
                            Label {
                                width: parent.width
                                visible: !home.shortPage
                                text: link.value; color: Theme.muted; font.pixelSize: home.dense ? 11 : 12
                            }
                        }
                        Icon {
                            id: arrow
                            visible: link.width > 194
                            anchors.verticalCenter: parent.verticalCenter
                            x: parent.width - (link.hot ? 20 : 24)
                            name: "chevron"; rotation: 90; size: 13
                            ink: link.hot ? Theme.rose : Theme.muted
                            Behavior on x { NumberAnimation { duration: Prefs.fast; easing.type: Easing.OutCubic } }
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
                        route: "layout"; glyph: "window"; title: Prefs.tr("Окна и столы", width < 160 ? "Windows" : "Windows & workspaces")
                        value: Prefs.tr("Отступы ", "Gaps ") + Prefs.desktop.gaps + " px  ·  " + Prefs.tr("Рамка ", "Ring ") + Prefs.desktop.ring + " px"
                    }
                    Link {
                        route: "motion"; glyph: "motion"; title: Prefs.tr("Анимации", "Motion")
                        value: "KUON " + (Prefs.motion ? Prefs.desktop.uiSpeed + "%" : Prefs.tr("выкл", "off"))
                            + "  ·  Niri " + (Prefs.desktop.windowMotion ? Prefs.desktop.windowSpeed + "%" : Prefs.tr("выкл", "off"))
                    }
                    Link {
                        route: "pointer"; glyph: "mouse"; title: Prefs.tr("Мышь и тачпад", width < 150 ? "Pointer" : "Mouse & touchpad")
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
                        route: "bindings"; glyph: "keyboard"; title: Prefs.tr("Сочетания", "Shortcuts")
                        value: Prefs.settingsShortcut + "  ·  " + Prefs.tr("Настройки", "Settings")
                    }
                }
            }
        }
        Card {
            id: styleCard
            width: Math.max(202, Math.round(home.width * .345))
            height: Math.max(quick.height, appearanceControls.height + 2 * home.inset)
            Column {
                id: appearanceControls
                x: home.inset; y: x; width: parent.width - 2 * x
                spacing: home.shortPage ? 5 : home.dense ? 7 : 12
                Heading {
                    visible: !home.tight
                    width: parent.width; height: home.dense ? 27 : 32
                    text: Prefs.tr("Оформление", "Appearance")
                }
                Hit {
                    id: scene
                    width: parent.width
                    height: home.tight ? 35 : home.shortPage ? 43 : home.dense ? 69 : 105
                    description: Prefs.tr("Изменить обои", "Change wallpaper")
                    border.color: activeFocus || hovered ? Theme.rose : Theme.line
                    onClicked: Ui.settings("wallpaper")
                    Wallpaper {
                        anchors.fill: parent; anchors.margins: 2
                        choice: home.wall.image; fit: home.wall.fit; dim: home.wall.dim; small: true
                    }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 2
                        gradient: Gradient {
                            GradientStop { position: 0.08; color: "transparent" }
                            GradientStop { position: 1; color: "#f50c0a0f" }
                        }
                    }
                    Label {
                        anchors { left: parent.left; leftMargin: 11; bottom: parent.bottom; bottomMargin: 8 }
                        font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.ivory; text: scene.description
                    }
                    Icon {
                        anchors { right: parent.right; bottom: parent.bottom; margins: 9 }
                        name: "arrow"; size: 16
                        rotation: scene.hovered ? -45 : 0
                        Behavior on rotation { NumberAnimation { duration: Prefs.duration; easing.type: Easing.OutCubic } }
                        ink: scene.hovered ? Theme.rose : Theme.ivory
                    }
                }
                Column {
                    width: parent.width
                    spacing: 5
                    Item {
                        width: parent.width; height: 18
                        Label {
                            text: Prefs.tr("Акцент", "Accent"); font.pixelSize: 14
                        }
                        Meta {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            color: Theme.rose; font.pixelSize: 11
                            text: ({rose:Prefs.tr("Пыльная роза", "Dusty rose"), wine:Prefs.tr("Кармин", "Carmine"),
                                    iris:Prefs.tr("Ирис", "Iris")})[Theme.accent] || Theme.rose.toString().toUpperCase()
                        }
                    }
                    Accents { dense: true; swatchHeight: home.tight ? 22 : home.shortPage ? 28 : home.dense ? 34 : 40 }
                }
                AccessibleSize { title: home.shortPage ? "" : Prefs.tr("Размер меню", "Menu size"); dense: true }
            }
        }
    }
}
