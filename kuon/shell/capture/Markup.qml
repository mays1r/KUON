pragma ComponentBehavior: Bound

import QtQuick
import "../theme"

Item {
    id: editor
    required property real density
    property string tool: "diagonal"
    property var marks: []
    property var draft: null
    readonly property bool typing: input.visible
    readonly property color stroke: Theme.rose
    readonly property int fontSize: 19
    clip: true

    function render(selection, callback) {
        // Qt applies the screen's device pixel ratio to the requested size.
        // Avoid an unnecessarily large offscreen texture on HiDPI outputs.
        // QScreen can round 1.5 up to 2. Use the frozen output's real scale.
        const dpr = Math.max(1, density);
        return drawing.grabToImage(callback, Qt.size(Math.ceil(selection.width / dpr),
                                                     Math.ceil(selection.height / dpr)));
    }
    function reset() {
        input.visible = false;
        draft = null;
        marks = [];
    }
    function undo() {
        if (typing) input.visible = false;
        else marks = marks.slice(0, -1);
    }
    function applyText() {
        if (!typing) return;
        input.visible = false;
        if (input.text.trim()) {
            marks = marks.concat([{kind:"text", x:input.x, y:input.y, label:input.text}]);
        }
        forceActiveFocus();
    }
    function lineTo(x, y) {
        draft = Object.assign({}, draft, {
            dx:Math.max(0, Math.min(width, x)) - draft.x,
            dy:Math.max(0, Math.min(height, y)) - draft.y
        });
    }
    component Line: Rectangle {
        y: -2.5; height: 5; radius: 2.5
        border.color: "#a0100f12"
        color: editor.stroke
    }
    // Only the draft changes during a drag.
    component Stroke: Item {
        id: mark
        required property var modelData
        readonly property real dx: modelData.dx ?? 0
        readonly property real dy: modelData.dy ?? 0
        x: modelData.x; y: modelData.y
        Rectangle {
            visible: mark.modelData.kind === "frame"
            x: Math.min(mark.dx, 0); y: Math.min(mark.dy, 0)
            width: Math.abs(mark.dx); height: Math.abs(mark.dy)
            color: "transparent"
            border.color: editor.stroke; border.width: 3
            Rectangle {
                anchors { fill: parent; margins: -1 }
                color: "transparent"; border.color: "#a0100f12"
            }
        }
        Item {
            id: shaft
            visible: mark.modelData.kind === "diagonal"
            width: Math.sqrt(mark.dx * mark.dx + mark.dy * mark.dy)
            transformOrigin: Item.Left
            rotation: Math.atan2(mark.dy, mark.dx) * 180 / Math.PI
            Line { width: shaft.width }
            Repeater {
                model: [-32, 32]
                Line {
                    required property int modelData
                    x: shaft.width - width
                    width: Math.min(15, shaft.width * .45)
                    rotation: modelData; transformOrigin: Item.Right
                }
            }
        }
        Text {
            visible: mark.modelData.kind === "text"
            text: mark.modelData.label || ""
            textFormat: Text.PlainText
            color: Theme.ivory; style: Text.Outline; styleColor: Theme.bg
            font.family: Theme.sans; font.weight: Font.Bold; font.pixelSize: editor.fontSize
        }
    }
    Item {
        id: drawing
        anchors.fill: parent
        Repeater {
            model: editor.marks
            Stroke {}
        }
        Stroke {
            visible: !!editor.draft
            modelData: editor.draft || {kind:"", x:0, y:0}
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: editor.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
        onPressed: mouse => {
            editor.applyText();
            if (editor.tool === "text") {
                input.x = Math.max(0, Math.min(mouse.x, width - 80));
                input.y = Math.max(0, Math.min(mouse.y - input.height / 2, height - input.height));
                input.text = "";
                input.visible = true;
                input.forceActiveFocus();
            } else {
                editor.draft = {kind:editor.tool, x:mouse.x, y:mouse.y, dx:0, dy:0};
            }
        }
        onPositionChanged: mouse => { if (editor.draft) editor.lineTo(mouse.x, mouse.y); }
        onCanceled: editor.draft = null
        onReleased: mouse => {
            if (!editor.draft) return;
            editor.lineTo(mouse.x, mouse.y);
            if (Math.abs(editor.draft.dx) + Math.abs(editor.draft.dy) > 3)
                editor.marks = editor.marks.concat([editor.draft]);
            editor.draft = null;
        }
    }
    Rectangle {
        visible: input.visible
        x: input.x; y: input.y; width: input.width; height: input.height
        color: Theme.layer; opacity: .9
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.rose }
    }
    TextInput {
        id: input
        visible: false
        width: parent.width - x; clip: true
        maximumLength: 100
        color: Theme.ivory; selectionColor: Theme.crimson
        font.family: Theme.sans; font.weight: Font.Bold; font.pixelSize: editor.fontSize
        // Consume Enter here so it cannot also activate the preview's Copy.
        Keys.onReturnPressed: editor.applyText()
        Keys.onEnterPressed: editor.applyText()
        Keys.onEscapePressed: { visible = false; editor.forceActiveFocus(); }
    }
}
