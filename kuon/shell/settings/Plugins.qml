pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"
import "../theme"

Column {
    id: page
    spacing: 12

    Heading {
        width: parent.width
        text: Prefs.tr("На панели", "On the panel")
        hint: Extensions.activeIds.length + " / " + Extensions.order.length
    }
    Note {
        visible: !!Prefs.desktop.plugins?.error
        color: Theme.rose
        text: Prefs.tr("Некоторые записи профиля не распознаны. Исходные данные сохранены.",
                       "Some profile entries could not be read. The original data is preserved.")
    }
    Repeater {
        model: Extensions.order.length
        delegate: Card {
            id: card
            required property int index
            readonly property string key: Extensions.order[index] || ""
            readonly property var spec: Extensions.info(key)
            readonly property var config: spec?.state
            readonly property bool running: !!Extensions.live[key]
            readonly property bool failed: !!Extensions.errors[key]
            readonly property string title: Extensions.label(spec?.name)
            width: page.width
            height: body.height + 28
            color: Theme.layer
            accent: running ? Theme.rose : Theme.edge
            Behavior on accent { ColorAnimation { duration: Prefs.fast } }

            Column {
                id: body
                x: 16; y: 14
                width: parent.width - 32
                spacing: 10
                Item {
                    width: parent.width; height: 40
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: card.spec?.icon || ""
                        size: 26
                        ink: card.running ? Theme.rose : Theme.muted
                    }
                    Column {
                        x: 38
                        width: Math.max(0, controls.x - x - 4)
                        spacing: 2
                        anchors.verticalCenter: parent.verticalCenter
                        Label {
                            width: parent.width
                            text: card.title
                            font.pixelSize: body.width < 420 ? 14 : 16
                            font.weight: Font.DemiBold
                        }
                        Meta { text: "v" + (card.spec?.version || "") }
                    }
                    Row {
                        id: controls
                        spacing: 4
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        Action {
                            icon: "chevron"
                            description: card.title + Prefs.tr(" выше", " up")
                            enabled: !!card.spec?.available && card.index > 0
                            onClicked: Extensions.set(card.key, "move", -1)
                        }
                        Action {
                            icon: "chevron"; rotation: 180
                            description: card.title + Prefs.tr(" ниже", " down")
                            enabled: !!card.spec?.available && card.index + 1 < Extensions.order.length
                            onClicked: Extensions.set(card.key, "move", 1)
                        }
                        Toggle {
                            checked: !!card.config?.enabled
                            enabled: !!card.spec?.available
                            description: card.title + " · " + hint
                            width: 118; height: 36
                            idle: Theme.raised
                            onClicked: Extensions.set(card.key, "enabled", !checked)
                        }
                    }
                }
                Note {
                    color: card.failed || !card.spec?.available ? Theme.rose : Theme.muted
                    text: !card.spec?.available
                        ? Prefs.tr("Плагин отсутствует или несовместим.", "Plugin missing or incompatible.")
                        : card.failed ? Prefs.tr("Ошибка запуска. Выключите плагин и попробуйте снова.",
                                                "Could not start. Switch off and try again.")
                                      : Extensions.label(card.spec.description)
                }
                Rectangle { width: parent.width; height: 1; color: Theme.line }
                Flow {
                    width: parent.width
                    visible: !!card.spec?.available
                    spacing: 10
                    Choice {
                        width: Math.min(body.width, Math.max(148, Math.floor((body.width - 20) / 3)))
                        title: Prefs.tr("Положение", "Position")
                        values: ["left", "right"]
                        labels: Prefs.ru ? ["Слева", "Справа"] : ["Left", "Right"]
                        current: card.config?.position
                        onPicked: value => Extensions.set(card.key, "position", value)
                    }
                    Repeater {
                        model: card.spec?.parameters.length || 0
                        Choice {
                            id: parameter
                            required property int index
                            readonly property var definition: card.spec?.parameters[index]
                            width: Math.min(body.width, Math.max(index === 0 ? 166 : 126, Math.floor((body.width - 20) / 3)))
                            title: Extensions.label(definition?.title)
                            values: definition?.values || []
                            labels: definition?.labels.map(pair => Extensions.label(pair)) || []
                            current: card.config?.options[definition?.key]
                            onPicked: value => Extensions.set(card.key, parameter.definition.key, value)
                        }
                    }
                }
            }
        }
    }
}
