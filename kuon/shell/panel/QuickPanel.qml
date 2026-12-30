import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"

PopupWindow {
    id: popup
    required property var host
    required property string outputName
    readonly property bool shown: Ui.popup && Ui.output === outputName
    readonly property var pages: ({audio:"Audio", network:"Network", bluetooth:"BluetoothPage", power:"Energy", calendar:"Calendar", inbox:"Inbox"})
    readonly property Item page: loader.item as Item
    readonly property real zoom: Prefs.zoom
    // PopupAnchor is opaque in the exported _Window module. Bind the live
    // anchor so output resizes keep the menu against the right edge.
    readonly property var placement: anchor
    Component.onCompleted: {
        placement.window = host;
        placement.rect.x = Qt.binding(() => host.width - 10);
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
        if (visible) Qt.callLater(() => page?.forceActiveFocus());
        else if (shown) Ui.close();
    }
    Frame {
        id: menu
        transformOrigin: Item.TopLeft
        scale: popup.zoom
        width: Math.floor(popup.width / scale)
        height: Math.floor(popup.height / scale)
        focus: true
        Keys.onEscapePressed: Ui.close()
        PageScroll {
            id: scroll
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 15; bottom: line.top; bottomMargin: 11 }
            contentHeight: loader.height + 4
            Loader {
                id: loader
                x: 3; y: 2; width: scroll.width - 9
                active: popup.shown
                source: active ? "../settings/" + popup.pages[Ui.view] + ".qml" : ""
                onLoaded: { scroll.contentY = 0; popup.page?.forceActiveFocus(); }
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
            icon: "settings"; label: Prefs.tr("Все настройки", "All settings"); ink: Theme.rose
            onClicked: Ui.settings(Ui.view === "inbox" ? "calendar" : Ui.view, popup.outputName)
        }
        Action {
            anchors { right: line.right; bottom: parent.bottom; bottomMargin: 11 }
            icon: "close"; description: Prefs.tr("Закрыть", "Close")
            onClicked: Ui.close()
        }
    }
}
