pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"

Choice {
    title: Prefs.tr("Размер текста и элементов меню", "Text and menu size")
    option: "size"
    values: [100, 110, 120]
    labels: ["100%", "110%", "120%"]
}
