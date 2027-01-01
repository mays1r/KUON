pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../theme"
import "Ink.js" as Ink

Item {
    id: editor
    required property real density
    property string tool: "diagonal"
    readonly property var colors: [Theme.rose, Theme.ivory, "#8ee0cf", "#f8c068", "#211922"]
    property int colorIndex: -1
    property int weight: 4
    readonly property color stroke: colors[colorIndex < 0 ? (tool === "text" ? 1 : 0) : colorIndex]
    readonly property int fontSize: 15 + weight
    readonly property bool typing: input.visible
    readonly property int count: marks.count
    property var draft: null
    property string path: ""
    clip: true

    function render(selection, callback) {
        // Qt applies the screen's device pixel ratio to the requested size.
        // QScreen can round 1.5 up to 2. Use the frozen output's real scale.
        const dpr = Math.max(1, density);
        return drawing.grabToImage(callback, Qt.size(Math.ceil(selection.width / dpr),
                                                     Math.ceil(selection.height / dpr)));
    }
    function clearDraft() {
        draft = null;
        path = "";
    }
    function reset() {
        input.visible = false;
        clearDraft();
        marks.clear();
    }
    function undo() {
        if (typing) { input.visible = false; forceActiveFocus(); }
        else if (draft) clearDraft();
        else if (marks.count) marks.remove(marks.count - 1);
    }
    function selectTool(name) {
        applyText();
        clearDraft();
        tool = name;
    }
    function applyText() {
        if (!typing) return;
        input.visible = false;
        if (input.text.trim()) {
            marks.append({posX:input.x, posY:input.y, label:input.text, curve:"", ink:String(stroke), weight});
        }
        forceActiveFocus();
    }
    function lineTo(x, y, finish) {
        const px = Math.round(2 * Math.max(0, Math.min(width, x))) / 2;
        const py = Math.round(2 * Math.max(0, Math.min(height, y))) / 2;
        const next = Ink.draw(draft, px, py, weight, finish);
        if (next || tool !== "pen") path = next;
    }

    ListModel { id: marks }
    component Stroke: Shape {
        id: mark
        required property string curve
        required property color ink
        required property int weight
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        visible: !!curve
        ShapePath {
            strokeWidth: mark.weight + 2
            strokeColor: mark.ink.hslLightness > .4 ? "#95100f12" : "#bde9dfd6"
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: mark.curve }
        }
        ShapePath {
            strokeWidth: mark.weight; strokeColor: mark.ink
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: mark.curve }
        }
    }

    Item {
        id: drawing
        anchors.fill: parent
        // Append/remove one delegate per edit. No full-screen canvas or
        // retained bitmap per mark, and only the draft changes during a drag.
        Repeater {
            model: marks
            Item {
                id: entry
                required property var model
                width: drawing.width; height: drawing.height
                Stroke { curve: entry.model.curve; ink: entry.model.ink; weight: entry.model.weight }
                Text {
                    x: entry.model.posX; y: entry.model.posY
                    visible: !!text; text: entry.model.label
                    textFormat: Text.PlainText
                    color: entry.model.ink; style: Text.Outline
                    styleColor: color.hslLightness > .4 ? Theme.bg : Theme.ivory
                    font.family: Theme.sans; font.weight: Font.Bold; font.pixelSize: 15 + entry.model.weight
                }
            }
        }
        Stroke { curve: editor.path; ink: editor.stroke; weight: editor.weight }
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
                editor.draft = Ink.begin(editor.tool, mouse.x, mouse.y);
            }
        }
        onPositionChanged: mouse => { if (editor.draft) editor.lineTo(mouse.x, mouse.y, false); }
        onCanceled: editor.clearDraft()
        onReleased: mouse => {
            if (!editor.draft) return;
            editor.lineTo(mouse.x, mouse.y, true);
            if (editor.path) marks.append({posX:0, posY:0, label:"", curve:editor.path,
                                           ink:String(editor.stroke), weight:editor.weight});
            editor.clearDraft();
        }
    }
    Rectangle {
        visible: input.visible
        x: input.x; y: input.y; width: input.width; height: input.height
        color: editor.stroke.hslLightness > .4 ? Theme.layer : Theme.ivory; opacity: .9
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.rose }
    }
    TextInput {
        id: input
        visible: false
        width: parent.width - x; clip: true
        maximumLength: 100
        color: editor.stroke; selectionColor: Theme.crimson
        font.family: Theme.sans; font.weight: Font.Bold; font.pixelSize: editor.fontSize
        Keys.onReturnPressed: editor.applyText()
        Keys.onEnterPressed: editor.applyText()
        Keys.onEscapePressed: { visible = false; editor.forceActiveFocus(); }
    }
}
