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
    WlrLayershell.keyboardFocus: context.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: Theme.bg

    required property string outputName
    readonly property var spec: Prefs.wallSpec(outputName)
    Wallpaper {
        anchors.fill: parent
        choice: root.spec.image
        fit: root.spec.fit
        dim: root.spec.dim
    }
    // Input on the wallpaper is already behind all applications and Nimb.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Ui.keyboardIsland || Ui.contextMenu || Ui.popup ? Qt.AllButtons : Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) context.showAt(mouse.x, mouse.y);
            else Ui.close();
        }
    }
    ContextMenu { id: context; host: root }
}
