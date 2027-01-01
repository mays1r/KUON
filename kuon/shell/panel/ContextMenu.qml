pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"

// The compositor confines and dismisses the pointer grab. The only surface
// added is this small popup, parented to the layer that received the click.
PopupWindow {
    id: popup
    required property var host
    property bool taskbar: false
    readonly property string kind: taskbar ? "panel-menu" : "desktop-menu"
    readonly property bool shown: Ui.view === kind && Ui.output === host.screen.name
    readonly property var entries: taskbar ? [
        ["panel", "panel", Prefs.tr("Настройки панели задач", "Taskbar settings")],
        ["plugins", "plugins", Prefs.tr("Параметры плагинов", "Plugin settings")],
        ["home", "settings", Prefs.tr("Общие настройки", "General settings")]
    ] : [
        ["display", "window", Prefs.tr("Настройки экрана", "Display settings")],
        ["wallpaper", "image", Prefs.tr("Изменить обои", "Change wallpaper")],
        ["style", "settings", Prefs.tr("Персонализация", "Personalization")]
    ]
    readonly property var placement: anchor
    property point origin: Qt.point(0, 0)
    readonly property real zoom: Prefs.zoom
    implicitWidth: Math.min(host.width - 12, Math.round(244 * zoom))
    implicitHeight: Math.round(120 * zoom)
    grabFocus: true
    visible: shown
    color: "transparent"

    function showAt(x, y) {
        origin = Qt.point(Math.round(x), Math.round(y));
        Ui.open(kind, host.screen.name);
    }
    Component.onCompleted: {
        placement.window = host;
        placement.rect.x = Qt.binding(() => Math.max(6, Math.min(origin.x, host.width - implicitWidth - 6)));
        placement.rect.y = Qt.binding(() => taskbar ? -5 - implicitHeight
            : Math.max(5, Math.min(origin.y, host.height - Theme.panelHeight - implicitHeight - 5)));
        placement.edges = Edges.Top | Edges.Left;
        placement.gravity = Edges.Bottom | Edges.Right;
    }
    onVisibleChanged: {
        if (visible) {
            menu.forceActiveFocus();
            enter.restart();
        } else if (shown) Ui.close();
    }

    Frame {
        id: menu
        transformOrigin: Item.TopLeft
        scale: popup.zoom
        width: Math.floor(popup.width / scale)
        height: Math.floor(popup.height / scale)
        focus: true
        Keys.onEscapePressed: Ui.close()
        Keys.onDownPressed: step(1)
        Keys.onUpPressed: step(-1)
        function step(delta) {
            const count = rows.count;
            let i = 0;
            while (i < count && !rows.itemAt(i).activeFocus) ++i;
            rows.itemAt(i === count ? (delta > 0 ? 0 : count - 1) : (i + count + delta) % count).forceActiveFocus();
        }
        NumberAnimation {
            id: enter; target: menu; property: "opacity"
            from: 0.55; to: 1; duration: Prefs.fast; easing.type: Easing.OutCubic
        }
        Rectangle { x: 12; y: 78; width: parent.width - 24; height: 1; color: Theme.line }
        Repeater {
            id: rows
            model: popup.shown ? popup.entries : []
            Action {
                required property int index
                required property var modelData
                x: 6; y: 7 + 34 * index + (index === 2 ? 6 : 0)
                width: menu.width - 12; height: 33
                icon: modelData[1]; label: modelData[2]
                onClicked: Ui.settings(modelData[0], popup.host.screen.name)
            }
        }
    }
}
