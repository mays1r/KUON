import QtQuick

// API 1. One object per enabled plugin. The two components are separate
// per-output views, instantiated only while needed by the panel.
QtObject {
    required property int api
    required property string pluginId
    required property Component widget
    required property Component details
    property string settingsRoute: "plugins"
    property string description: ""
    property int normalWidth: 132
    property int compactWidth: 88
    property list<string> feeds: []
    property var options: ({})
    property var samples: null
    signal start()
    signal stop()
}
