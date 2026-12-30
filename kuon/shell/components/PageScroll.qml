import QtQuick

Flickable {
    id: viewport
    clip: true
    contentWidth: width
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    function reveal(item) {
        if (!item || !visible || !height) return;
        let ancestor = item;
        while (ancestor && ancestor !== contentItem) ancestor = ancestor.parent;
        if (!ancestor) return;
        const y = item.mapToItem(contentItem, 0, 0).y;
        const end = y + item.height;
        if (y < contentY) contentY = Math.max(0, y - 8);
        else if (end > contentY + height) contentY = Math.max(0, Math.min(contentHeight, end + 8) - height);
    }
    Connections {
        target: viewport.Window.window
        function onActiveFocusItemChanged() {
            viewport.reveal(viewport.Window.window.activeFocusItem);
        }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
            const dir = event.key === Qt.Key_PageDown ? 1 : -1;
            contentY = Math.max(0, Math.min(contentHeight - height, contentY + .8 * height * dir));
            event.accepted = true;
        }
    }
}
