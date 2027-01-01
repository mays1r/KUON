pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"
import "../theme"

Column {
    id: page
    spacing: 8

    Heading {
        width: parent.width
        height: 27
        text: Prefs.tr("Панель и Нимб", "Panel & Nimb")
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
            height: body.height + 2 * body.y
            color: Theme.layer
            accent: running ? Theme.rose : Theme.edge
            Behavior on accent { ColorAnimation { duration: Prefs.fast } }

            Column {
                id: body
                x: 16; y: 8
                width: parent.width - 32
                spacing: 6
                Item {
                    width: parent.width; height: Math.max(40, names.height)
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: card.spec?.icon || ""
                        size: 26
                        ink: card.running ? Theme.rose : Theme.muted
                    }
                    Column {
                        id: names
                        x: 38
                        width: Math.max(0, controls.x - x - 6)
                        anchors.verticalCenter: parent.verticalCenter
                        Row {
                            width: parent.width
                            spacing: 9
                            Label {
                                id: name
                                width: Math.min(implicitWidth, parent.width - (version.visible ? version.width + 9 : 0))
                                text: card.title
                                font.pixelSize: body.width < 420 ? 14 : 16
                                font.weight: Font.DemiBold
                            }
                            Meta {
                                id: version
                                visible: parent.width > 274
                                anchors.baseline: name.baseline
                                font.pixelSize: 11
                                text: "v" + (card.spec?.version || "")
                            }
                        }
                        Note {
                            color: card.failed || !card.spec?.available ? Theme.rose : Theme.muted
                            font.pixelSize: 12
                            text: !card.spec?.available
                                ? Prefs.tr("Плагин отсутствует или несовместим.", "Plugin missing or incompatible.")
                                : card.failed ? Prefs.tr("Ошибка запуска. Выключите плагин и попробуйте снова.",
                                                        "Could not start. Switch off and try again.")
                                              : Extensions.label(card.spec.description)
                        }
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
                    visible: card.key === "thermal" && card.running && !!Extensions.samples?.thermal &&
                        !Extensions.samples.thermal.discovering && !Extensions.samples.thermal.path
                    text: Prefs.tr("Нет доступного датчика CPU. Опрос остановлен.",
                                   "No readable CPU sensor. Sampling stopped.")
                }
                Rectangle { width: parent.width; height: 1; color: Theme.line }
                Flow {
                    width: parent.width
                    visible: !!card.spec?.available
                    spacing: 10
                    Choice {
                        width: Math.min(body.width, Math.max(196, Math.floor((body.width - 20) * 0.36)))
                        dense: true
                        title: Prefs.tr("Положение", "Position")
                        values: card.spec?.positions || []
                        labels: values.map(p => p === "nimb" ? Prefs.tr("Нимб", "Nimb")
                            : p === "left" ? Prefs.tr("Слева", "Left") : Prefs.tr("Справа", "Right"))
                        current: card.config?.position
                        onPicked: value => Extensions.set(card.key, "position", value)
                    }
                    Repeater {
                        model: card.spec?.parameters.length || 0
                        Choice {
                            id: parameter
                            dense: true
                            required property int index
                            readonly property var definition: card.spec?.parameters[index]
                            width: Math.min(body.width, Math.max(index === 0 ? 166 : 126, Math.floor((body.width - 20) * 0.32)))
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
