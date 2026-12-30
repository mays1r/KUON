import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"
import "../services"

// QS creates its platform-specific PanelWindow at runtime. The shipped
// tooling metadata describes the abstract interface.
PanelWindow { // qmllint disable uncreatable-type
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "kuon-paper"
    exclusionMode: ExclusionMode.Ignore
    // Keyboard invocation may start with the cursor far from the island.
    // Only the wallpaper behind windows listens for this outside click.
    mask: Region {
        width: Ui.keyboardIsland ? root.width : 0
        height: root.height
    }
    color: Theme.bg

    MouseArea {
        anchors.fill: parent
        enabled: Ui.keyboardIsland
        onPressed: Ui.close()
    }

    Wallpaper { anchors.fill: parent; choice: Prefs.wallpaper }
}
