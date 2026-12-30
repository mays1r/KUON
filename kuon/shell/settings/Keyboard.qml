pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"

Column {
    spacing: 16
    Heading { width: parent.width; text: Prefs.tr("Ввод", "Typing"); hint: "XKB" }
    Choice {
        title: Prefs.tr("Раскладки", "Layouts")
        option: "layouts"
        values: ["us,ru", "ru,us", "us", "ru", "us,de", "us,fr", "us,ua", "us,ru,ua"]
        labels: values.map(s => s.toUpperCase().replace(/,/g, " · "))
    }
    Note {
        text: (Niri.layouts.names?.[Niri.layouts.current_idx] || "—") + "    /    "
              + (Prefs.controls === "base" ? Prefs.mod + "+Ctrl+Space" : "Alt+Shift")
    }
    Heading { width: parent.width; text: Prefs.tr("Повтор клавиш", "Key repeat") }
    OptionRange {
        option: "delay"; label: Prefs.tr("Задержка", "Delay")
        from: 150; to: 1000; step: 10; suffix: Prefs.tr(" мс", " ms")
    }
    OptionRange {
        option: "rate"; label: Prefs.tr("Частота", "Rate")
        from: 5; to: 80; suffix: Prefs.tr(" / с", " / s")
    }
    Note { text: Prefs.tr("В открытых приложениях задержка и частота могут обновиться после их перезапуска.", "Open applications may need restarting to pick up the new delay and rate.") }
}
