import QtQuick
import "../services"

RangeBar {
    id: bar
    required property string option
    property string suffix: ""
    property int draft: Prefs.desktop[option]
    property bool dirty: false
    width: parent.width
    implicitHeight: 57
    displayValue: String(value) + suffix
    value: dirty ? draft : Prefs.desktop[option]
    onMoved: next => {
        dirty = true;
        draft = next;
        save.restart();
    }
    Timer {
        id: save
        interval: 250
        onTriggered: {
            if (Personal.busy || bar.sliding) restart();
            else {
                Personal.request(bar.option, bar.draft);
                bar.dirty = false;
            }
        }
    }
    Component.onDestruction: if (dirty && !Personal.busy) Personal.request(option, draft)
}
