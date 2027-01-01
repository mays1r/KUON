pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../services"
import "../components"

Frame {
    id: bar
    required property var viewRef
    required property Markup markup
    readonly property var session: viewRef.controller
    readonly property bool editing: viewRef.editing
    readonly property bool committing: editing || viewRef.windowMode
    readonly property bool compact: viewRef.width < 940
    width: actions.implicitWidth + 16
    height: 54
    transformOrigin: Item.Bottom
    scale: Math.min(1, (viewRef.width - 16) / width)

    component Divider: Rectangle {
        width: 1; height: 22; y: 7; color: Theme.line
    }
    component Tool: Action {
        height: 36
        inset: 9
        width: label ? implicitWidth : 36
        enabled: !bar.session.busy
    }

    Row {
        id: actions
        anchors.centerIn: parent
        spacing: 5
        Meta {
            visible: !bar.committing && !bar.viewRef.failed
            height: 36; leftPadding: 9; rightPadding: 9
            font.letterSpacing: 1.5; font.pixelSize: 11; font.weight: Font.Bold
            color: Theme.rose
            text: "KUON  /  CAPTURE"
        }
        Divider { visible: !bar.committing && !bar.viewRef.failed }
        Tool {
            visible: !bar.viewRef.failed
            icon: "capture"
            label: bar.committing ? (bar.compact ? "" : Prefs.tr("Заново", "Reselect")) : Prefs.tr("Область", "Region")
            description: Prefs.tr("Выделить область заново", "Reselect region")
            selected: !bar.committing
            onClicked: bar.viewRef.select()
        }
        Tool {
            visible: !bar.committing && !bar.viewRef.failed
            icon: "monitor"; label: Prefs.tr("Весь экран", "Full screen")
            enabled: bar.viewRef.available
            onClicked: bar.viewRef.whole()
        }
        Tool {
            visible: !bar.committing && !bar.viewRef.failed && !!bar.session.data.window
            icon: "window"; label: Prefs.tr("Окно", "Window")
            onClicked: bar.viewRef.activeWindow()
        }
        Tool {
            visible: bar.viewRef.failed
            icon: "capture"; label: Prefs.tr("Открыть снимки Niri", "Open Niri capture")
            onClicked: bar.session.fallback()
        }
        Divider { visible: bar.editing }
        Repeater {
            model: bar.editing ? [
                ["diagonal", Prefs.tr("Стрелка", "Arrow")],
                ["frame", Prefs.tr("Рамка", "Frame")],
                ["text", Prefs.tr("Текст", "Text")]
            ] : []
            Tool {
                required property var modelData
                icon: modelData[0]
                description: modelData[1]
                label: bar.compact ? "" : description
                selected: bar.markup.tool === icon
                onClicked: { bar.markup.applyText(); bar.markup.tool = icon; }
            }
        }
        Tool {
            visible: bar.editing
            icon: "undo"; description: Prefs.tr("Отменить правку", "Undo edit")
            enabled: !bar.session.busy && (bar.markup.typing || bar.markup.marks.length > 0)
            onClicked: bar.markup.undo()
        }
        Divider { visible: bar.committing }
        Tool {
            visible: bar.committing
            icon: "copy"; label: Prefs.tr("Копировать", "Copy")
            enabled: !bar.session.busy && bar.viewRef.canCopy
            idle: Theme.selected; ink: Theme.rose
            onClicked: bar.viewRef.submit("copy")
        }
        Tool {
            visible: bar.committing
            icon: "save"; label: bar.viewRef.windowMode ? Prefs.tr("PNG и копия", "Save PNG + copy") : Prefs.tr("Сохранить PNG", "Save PNG")
            onClicked: bar.viewRef.submit("save")
        }
        Divider {}
        Tool {
            icon: "close"; label: Prefs.tr("Отмена", "Cancel")
            onClicked: bar.viewRef.cancel()
        }
    }
    Rectangle {
        visible: !!help.text
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: 7 }
        color: Theme.layer; radius: 3
        width: Math.min(bar.viewRef.width - 20, help.implicitWidth + 22)
        height: 26
        Label {
            id: help
            anchors.centerIn: parent; width: parent.width - 16
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle; font.pixelSize: 12
            color: bar.session.error ? Theme.rose : Theme.ivory
            text: bar.viewRef.failed ? "" : bar.session.busy ? Prefs.tr("Подготовка PNG…", "Preparing PNG…")
                : bar.session.error ? Prefs.tr("Не удалось выполнить действие. Повторите попытку.", "Action failed. Please try again.")
                : !bar.committing ? Prefs.tr("Выделите область мышью", "Drag to select a region") + "    ·    " + bar.viewRef.outputName
                : !bar.viewRef.canCopy ? Prefs.tr("Для копирования нужен пакет wl-clipboard", "Install wl-clipboard to enable copying")
                : bar.markup.typing ? Prefs.tr("Enter — добавить текст    ·    Esc — убрать", "Enter to apply text    ·    Esc to discard")
                : "Ctrl+C    ·    Ctrl+S   →   " + (bar.session.data.directory || "")
        }
    }
}
