import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"

PopupWindow {
    id: popup
    required property var host
    required property string outputName
    readonly property bool extension: !!Ui.plugin
    readonly property var runtime: extension ? Extensions.live[Ui.plugin] : null
    readonly property bool shown: Ui.popup && Ui.output === outputName && (!extension || !!runtime)
    readonly property var loader: extension ? details : settingsPage
    readonly property var pages: ({audio:"Audio", network:"Network", bluetooth:"BluetoothPage", power:"Energy", calendar:"Calendar", inbox:"Inbox"})
    readonly property Item page: loader.item as Item
    readonly property real zoom: Prefs.zoom
    // PopupAnchor is opaque in the exported _Window module. Bind the live
    // anchor so output resizes keep the menu against the right edge.
    readonly property var placement: anchor
    Component.onCompleted: {
        placement.window = host;
        placement.rect.x = Qt.binding(() => extension
            ? Math.min(host.width - 10, Math.max(implicitWidth + 10, Math.round(Ui.pluginCenter + implicitWidth / 2)))
            : host.width - 10);
        placement.rect.y = -8;
        placement.edges = Edges.Top | Edges.Right;
        placement.gravity = Edges.Top | Edges.Left;
    }
    grabFocus: true
    color: "transparent"
    implicitWidth: Math.min(host.width - 24, Math.round(380 * zoom))
    implicitHeight: Math.min(host.screen.height - Theme.panelHeight - Theme.nimbHeight - 24,
                             Math.round((Math.max(110, loader.height) + 88) * zoom))
    visible: shown
    onVisibleChanged: {
        if (visible) {
            enter.restart();
            Qt.callLater(() => page?.forceActiveFocus());
        }
        else if (shown) Ui.close();
    }
    Frame {
        id: menu
        transformOrigin: Item.TopLeft
        scale: popup.zoom
        width: Math.floor(popup.width / scale)
        height: Math.floor(popup.height / scale)
        focus: true
        property real reveal: 1
        opacity: 0.4 + .6 * reveal
        transform: Translate { y: 9 * (1 - menu.reveal) }
        NumberAnimation {
            id: enter; target: menu; property: "reveal"
            from: 0; to: 1; duration: Prefs.duration; easing.type: Easing.OutCubic
        }
        Keys.onEscapePressed: Ui.close()
        PageScroll {
            id: scroll
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 15; bottom: line.top; bottomMargin: 11 }
            contentHeight: popup.loader.height + 4
            Loader {
                id: settingsPage
                x: 3; y: 2; width: scroll.width - 9
                active: popup.shown && !popup.extension
                // The route can change before the previous popup has unmapped.
                source: active && popup.pages[Ui.view] ? "../settings/" + popup.pages[Ui.view] + ".qml" : ""
                onLoaded: { scroll.contentY = 0; popup.page?.forceActiveFocus(); }
            }
            Loader {
                id: details
                x: 3; y: 2; width: scroll.width - 9
                active: popup.shown && popup.extension
                sourceComponent: active ? popup.runtime?.details ?? null : null
                onLoaded: {
                    scroll.contentY = 0;
                    popup.page?.forceActiveFocus();
                    appear.restart();
                }
                NumberAnimation {
                    id: appear; target: details; property: "opacity"
                    from: 0.3; to: 1; duration: Prefs.duration; easing.type: Easing.OutCubic
                }
            }
        }
        ScrollMark { anchors { top: scroll.top; bottom: scroll.bottom; right: scroll.right } view: scroll }
        Rectangle {
            id: line
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14; bottomMargin: 56 }
            height: 1; color: Theme.line
        }
        Action {
            anchors { left: line.left; bottom: parent.bottom; bottomMargin: 11 }
            icon: "settings"; ink: Theme.rose
            label: !popup.extension ? Prefs.tr("Все настройки", "All settings")
                 : popup.runtime?.settingsRoute === "network" ? Prefs.tr("Настройки сети", "Network settings")
                 : Prefs.tr("Плагины", "Plugins")
            onClicked: Ui.settings(popup.extension ? popup.runtime?.settingsRoute
                                    : Ui.view === "inbox" ? "calendar" : Ui.view, popup.outputName)
        }
        Action {
            anchors { right: line.right; bottom: parent.bottom; bottomMargin: 11 }
            icon: "close"; description: Prefs.tr("Закрыть", "Close")
            onClicked: Ui.close()
        }
    }
}
