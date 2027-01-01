pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"
import "../services"
import "Geometry.js" as Geometry

PanelWindow { // qmllint disable uncreatable-type
    id: view
    required property var controller
    required property string outputName
    readonly property var frame: controller.data.frames?.[outputName]
    readonly property bool current: Ui.output === outputName
    readonly property bool selecting: Ui.capturePhase === "select"
    readonly property bool editing: current && Ui.capturePhase === "preview"
    readonly property bool windowMode: current && Ui.capturePhase === "window"
    readonly property bool failed: Ui.capturePhase === "error" || !!frame && picture.status === Image.Error
    readonly property bool available: !!frame && picture.status === Image.Ready
    readonly property bool drawing: selector.pressed
    readonly property bool canCopy: windowMode || !!controller.data.clipboard
    property point start
    property point end
    property rect crop
    readonly property real ratio: editing ? Math.max(.01, Math.min(1, (width - 48) / Math.max(1, crop.width),
                                                (height - 170) / Math.max(1, crop.height))) : 1

    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kuon-capture"
    WlrLayershell.keyboardFocus: current ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: controller.open && (!!frame || (failed && current))
    color: Theme.bg

    function select() {
        if (controller.busy) return;
        editor.reset();
        controller.error = "";
        Ui.output = outputName;
        Ui.capturePhase = "select";
        stage.forceActiveFocus();
    }
    function preview(rectangle) {
        if (rectangle.width < 1 || rectangle.height < 1) return;
        crop = rectangle;
        Ui.output = outputName;
        Ui.capturePhase = "preview";
        stage.forceActiveFocus();
    }
    function whole() {
        if (available) preview(Qt.rect(0, 0, frame.width, frame.height));
    }
    function activeWindow() {
        Ui.output = outputName;
        Ui.capturePhase = "window";
        stage.forceActiveFocus();
    }
    function submit(action) {
        if (controller.busy || !(editing || windowMode) || (action === "copy" && !canCopy)) return;
        if (editor.draft) return;
        editor.applyText();
        controller.submit(action, crop, editing && editor.count ? editor : null);
    }
    function cancel() {
        if (!controller.busy) Ui.close();
    }

    Item {
        id: stage
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: view.cancel()
        Keys.onPressed: event => {
            if (view.controller.busy || (editor.typing && !event.matches(StandardKey.Save))) return;
            if (event.matches(StandardKey.Copy) || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                view.submit("copy");
            else if (event.matches(StandardKey.Save)) view.submit("save");
            else if (view.editing && !event.modifiers && event.key >= Qt.Key_1 && event.key <= Qt.Key_5)
                editor.selectTool(["diagonal", "frame", "oval", "pen", "text"][event.key - Qt.Key_1]);
            else if (event.matches(StandardKey.Undo) && view.editing) editor.undo();
            else if (event.key === Qt.Key_Backspace && (view.editing || view.windowMode)) view.select();
            else return;
            event.accepted = true;
        }

        // Display a crop of the same frozen frame. Do not decode it again,
        // scale the saved pixels or photograph a second, later frame.
        Item {
            id: sheet
            anchors { centerIn: parent; verticalCenterOffset: view.editing ? -28 : 0 }
            width: view.editing ? view.crop.width * view.ratio : parent.width
            height: view.editing ? view.crop.height * view.ratio : parent.height
            clip: true
            Image {
                id: picture
                source: view.frame?.uri || ""
                asynchronous: true
                cache: false
                x: view.editing ? -view.crop.x * view.ratio : 0
                y: view.editing ? -view.crop.y * view.ratio : 0
                width: view.editing ? (view.frame?.width || 0) * view.ratio : parent.width
                height: view.editing ? (view.frame?.height || 0) * view.ratio : parent.height
            }
            Markup {
                id: editor
                density: view.frame && view.width ? view.frame.width / view.width : 1
                visible: view.editing
                enabled: !view.controller.busy
                anchors.fill: parent
            }
        }

        // Four flat rectangles leave the exact selected pixels undimmed.
        Item {
            id: shade
            visible: !view.editing
            anchors.fill: parent
            readonly property color tint: view.selecting ? "#650b0a0c" : "#c40b0a0c"
            Rectangle { width: parent.width; height: field.y; color: shade.tint }
            Rectangle { y: field.y + field.height; width: parent.width; height: parent.height - y; color: shade.tint }
            Rectangle { y: field.y; width: field.x; height: field.height; color: shade.tint }
            Rectangle { x: field.x + field.width; y: field.y; width: parent.width - x; height: field.height; color: shade.tint }
        }
        Rectangle {
            id: field
            x: view.drawing ? Math.min(view.start.x, view.end.x) : 0
            y: view.drawing ? Math.min(view.start.y, view.end.y) : 0
            width: view.drawing ? Math.abs(view.end.x - view.start.x) : 0
            height: view.drawing ? Math.abs(view.end.y - view.start.y) : 0
            visible: view.drawing
            color: "transparent"; border.color: Theme.rose
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    x: (index % 2) * field.width - 3; y: (index > 1 ? field.height : 0) - 3
                    width: 6; height: 6; color: Theme.ivory
                }
            }
            Rectangle {
                x: Math.max(2, Math.min(field.x, stage.width - width - 2)) - field.x
                y: field.y > 32 ? -31 : 3
                width: dimensions.implicitWidth + 16; height: 26; color: Theme.card; radius: 3
                Meta {
                    id: dimensions
                    anchors.centerIn: parent; color: Theme.ivory
                    text: view.drawing ? selector.pixels.slice(2).join(" × ") + " px" : ""
                }
            }
        }
        MouseArea {
            id: selector
            anchors.fill: parent
            enabled: view.selecting && view.available
            cursorShape: Qt.CrossCursor
            readonly property var pixels: view.frame ? Geometry.crop(view.start, view.end, width, height, view.frame) : []
            function bound(x, y) {
                return Qt.point(Math.max(0, Math.min(x, width)), Math.max(0, Math.min(y, height)));
            }
            onPressed: mouse => {
                Ui.output = view.outputName;
                view.start = bound(mouse.x, mouse.y);
                view.end = view.start;
            }
            onPositionChanged: mouse => view.end = bound(mouse.x, mouse.y)
            onReleased: mouse => {
                view.end = bound(mouse.x, mouse.y);
                view.preview(Qt.rect(pixels[0], pixels[1], pixels[2], pixels[3]));
            }
        }

        Frame {
            visible: view.windowMode || view.failed
            anchors.centerIn: parent
            width: Math.min(448, parent.width - 36); height: 155
            Icon { x: 21; y: 19; name: view.failed ? "info" : "window"; ink: Theme.rose; size: 21 }
            Meta {
                x: 52; y: 21; color: Theme.rose
                text: view.failed ? "KUON CAPTURE" : Prefs.tr("АКТИВНОЕ ОКНО", "ACTIVE WINDOW")
                font.letterSpacing: 1.5
            }
            Label {
                x: 21; y: 50; width: parent.width - 42
                text: view.failed ? Prefs.tr("Не удалось получить снимок", "Could not take a screenshot") : view.controller.data.window || ""
                font.pixelSize: 18; font.weight: Font.Bold
            }
            Label {
                x: 21; y: 84; width: parent.width - 42
                font.pixelSize: 13; wrapMode: Text.Wrap; color: Theme.muted
                text: view.failed ? Prefs.tr("Проверьте пакет grim и доступ к экрану. Можно открыть инструмент Niri.",
                        "Check grim and screen access. You can use Niri’s capture tool instead.")
                    : Prefs.tr("Niri снимет это окно после подтверждения. При сохранении PNG снимок также попадёт в буфер обмена.",
                        "Niri captures this window on confirmation. Saving a PNG also copies it to the clipboard.")
            }
        }
        CaptureBar {
            viewRef: view
            markup: editor
            visible: !view.drawing && (view.current || view.selecting)
            anchors { bottom: parent.bottom; bottomMargin: 17; horizontalCenter: parent.horizontalCenter }
        }
        Rectangle {
            visible: view.editing
            x: sheet.x - 2; y: sheet.y - 2; width: sheet.width + 4; height: sheet.height + 4
            color: "transparent"; border.color: Theme.dim
        }
        Meta {
            visible: view.editing
            anchors { top: parent.top; topMargin: 24; horizontalCenter: parent.horizontalCenter }
            color: Theme.rose; font.letterSpacing: 1.2
            text: "KUON  /  CAPTURE     " + view.crop.width + " × " + view.crop.height + " px"
        }
    }
}
