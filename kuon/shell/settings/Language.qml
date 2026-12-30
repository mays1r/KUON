pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../components"
import "../services"

Item {
    id: page
    implicitHeight: 272
    Heading {
        id: heading
        width: parent.width
        text: Prefs.tr("Язык интерфейса", "Interface language")
    }
    Column {
        id: languages
        anchors { left: parent.left; right: parent.right; top: heading.bottom; topMargin: 16 }
        spacing: 8
        Repeater {
            model: [{code:"ru", title:"Русский"}, {code:"en", title:"English"}]
            Hit {
                id: lang
                required property var modelData
                description: modelData.title
                width: languages.width
                height: page.height < 290 ? 48 : 60
                selected: Prefs.data.language === modelData.code
                idle: Theme.layer
                border.color: selected || activeFocus ? Theme.tint : Theme.edge
                onClicked: Prefs.change("language", modelData.code)
                Meta {
                    x: 16; anchors.verticalCenter: parent.verticalCenter
                    text: lang.modelData.code.toUpperCase()
                    color: lang.selected ? Theme.rose : Theme.muted
                    font.letterSpacing: 1.4
                }
                Label {
                    x: 60; anchors.verticalCenter: parent.verticalCenter
                    text: lang.modelData.title; font.weight: Font.Medium
                }
                Icon {
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    name: "check"; ink: Theme.rose; visible: lang.selected
                }
            }
        }
    }
    Label {
        anchors { left: parent.left; right: parent.right; top: languages.bottom; topMargin: 16 }
        text: Prefs.tr("Язык меняется только в KUON. Переключить раскладку клавиатуры можно сочетанием ",
                       "This changes the language of KUON only. Switch keyboard layouts with ")
              + (Prefs.controls === "base" ? Prefs.mod + "+Ctrl+Space." : "Alt+Shift.")
        wrapMode: Text.WordWrap
        font.pixelSize: 13
        color: Theme.muted
    }
}
