pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"

Column {
    spacing: 16
    Heading { width: parent.width; text: Prefs.tr("Чтение и движение", "Reading & motion") }
    AccessibleSize {}
    Note {
        text: Prefs.tr("Размер применяется к Пуску, настройкам, поиску и всплывающим панелям. Для всего рабочего стола измените масштаб экрана.",
                       "Size applies to Start, Settings, Search and panel menus. Use display scaling for the entire desktop.")
    }
    Toggle {
        width: parent.width; title: Prefs.tr("Уменьшить движение в KUON", "Reduce motion in KUON")
        checked: !Prefs.motion
        onClicked: Personal.request("animations", checked)
    }
    Toggle {
        width: parent.width; title: Prefs.tr("Уменьшить движение окон Niri", "Reduce Niri window motion")
        checked: !Prefs.desktop.windowMotion
        onClicked: Personal.request("windowMotion", checked)
    }
    Note {
        text: Prefs.tr("Эти переключатели отключают соответствующие анимации. Сохранённые значения скорости останутся прежними.",
                       "These switches disable the corresponding animations. Your speed settings are kept.")
    }
    Action {
        width: parent.width; icon: "arrow"; label: Prefs.tr("Скорость анимаций", "Animation speed")
        onClicked: Ui.settings("motion")
    }
}
