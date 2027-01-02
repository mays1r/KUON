pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

Column {
    id: page
    spacing: 11
    property string picker: ""
    property bool cloud: false
    property string scope: "settings"
    readonly property var presets: Prefs.desktop.style?.presets || []
    property int presetIndex: 0
    onPresetsChanged: {
        if (presetIndex >= presets.length) presetIndex = 0;
        if (scope === "preset" && !presets.length) scope = "settings";
    }
    readonly property var review: Profiles.review?.remote ? null : Profiles.review
    readonly property bool main: !cloud && !picker && !review
    Component.onCompleted: {
        if (Profiles.pickPreset && presets.length) scope = "preset";
        Profiles.pickPreset = false;
        Qt.callLater(() => Profiles.request("list"));
    }

    function kind(name) {
        if (name === "preset") return Prefs.tr("Тема KUON", "KUON theme");
        if (name === "before") return Prefs.tr("Перед восстановлением", "Before restore");
        if (name === "settings") return Prefs.tr("Настройки", "Settings");
        if (name === "wallpaper") return Prefs.tr("Настройки и обои", "Settings and wallpaper");
        if (name === "portable" || name === "import") return Prefs.tr("Импорт", "Imported");
        return Prefs.tr("Полная копия", "Full backup");
    }
    function summary() {
        if (Profiles.busy) {
            if (Profiles.operation === "restore") return Prefs.tr("Восстанавливаем профиль…", "Restoring profile…");
            if (Profiles.operation === "inspect") return Prefs.tr("Проверяем архив…", "Checking archive…");
            return Prefs.tr("Работа с файлами…", "Working with files…");
        }
        if (Profiles.error) {
            const errors = {
                invalid: Prefs.tr("Копия не прошла проверку формата, файлов или настроек.", "Backup failed format, file or settings validation."),
                changed: Prefs.tr("Профиль или архив изменился. Проверьте копию заново.", "Profile or archive changed. Check the backup again."),
                busy: Prefs.tr("Профиль занят. Попробуйте ещё раз.", "Profile busy. Try again."),
                preview: Prefs.tr("В предпросмотре доступна только временная папка.", "Only the temporary folder is available in preview."),
                recovery: Prefs.tr("Не удалось завершить откат. Проверьте копию перед восстановлением.", "Rollback was incomplete. Check the pre-restore backup."),
                space: Prefs.tr("Недостаточно места на диске.", "Not enough disk space."),
                size: Prefs.tr("Профиль превышает лимит в 1 ГиБ или 512 файлов.", "Profile exceeds 1 GiB or 512 files."),
                config: Prefs.tr("Niri отклонил настройки. Профиль сохранён.", "Niri rejected the settings. The original profile was kept.")
            };
            return errors[Profiles.error] || Prefs.tr("Не удалось прочитать или записать файлы. Проверьте путь и права.", "Could not read or write files. Check the path and permissions.");
        }
        switch (Profiles.done) {
        case "create": return scope === "preset" ? Prefs.tr("Тема сохранена. Выберите «Экспорт ZIP».", "Theme saved. Choose Export ZIP.")
            : Prefs.tr("Копия профиля сохранена.", "Profile backup saved.");
        case "preset": return Prefs.tr("Тема добавлена в «Мои темы». Оформление не изменилось.", "Added to My themes. Your current look is unchanged.");
        case "import": return Prefs.tr("Копия добавлена. Текущий профиль не изменён.", "Backup added. Current profile unchanged.");
        case "export": return Prefs.tr("Копия экспортирована.", "Backup exported.");
        case "restore": return Prefs.tr("Профиль восстановлен. Для экранов и автозапуска войдите заново.", "Profile restored. Sign in again for display and startup settings.");
        default: return scope === "full" ? Prefs.tr("Все параметры KUON, списки приложений, экраны и все импортированные обои. Только локально.",
                "All KUON settings, app lists, displays and all imported wallpapers. Local only.")
            : Prefs.tr("Оформление, язык, сочетания, окна, панель, плагины и анимации.",
                "Appearance, language, shortcuts, windows, panel, plugins and motion.");
        }
    }
    Choice {
        visible: !page.picker && !Profiles.review
        enabled: !Profiles.busy
        values: [false, true]
        labels: [Prefs.tr("На устройстве", "On device"), "GitHub"]
        current: page.cloud
        onPicked: v => {
            Profiles.error = "";
            Profiles.done = "";
            page.cloud = v;
        }
    }
    Loader {
        active: page.cloud
        visible: active; width: parent.width
        sourceComponent: GitProfile {}
    }
    Loader {
        active: !!page.picker
        width: parent.width
        visible: active
        sourceComponent: ArchivePicker {
            exporting: page.picker === "export"
            onCancel: page.picker = ""
            onAccepted: path => {
                if (exporting) Profiles.request("export", [Profiles.selected, path]);
                else Profiles.request("inspect", [path]);
                page.picker = "";
            }
        }
    }
    Column {
        visible: page.main; width: parent.width; spacing: 11
        Heading { width: parent.width; text: Prefs.tr("Состав копии", "Backup contents"); hint: "ZIP  /  SHA-256" }
        Choice {
            values: page.presets.length ? ["settings", "wallpaper", "full", "preset"] : ["settings", "wallpaper", "full"]
            current: page.scope; dense: true
            labels: [Prefs.tr("Настройки", "Settings"), Prefs.tr("+ текущие обои", "+ current wallpaper"), Prefs.tr("Полная копия", "Full backup"), Prefs.tr("Тема", "Theme")]
            enabled: !Profiles.busy
            onPicked: v => { page.scope = v; Profiles.done = ""; Profiles.error = ""; }
        }
        Row {
            width: parent.width; spacing: 8; visible: page.scope === "preset"
            Action {
                icon: "arrow"; rotation: 180; idle: Theme.raised; enabled: page.presetIndex > 0
                description: Prefs.tr("Предыдущая тема", "Previous theme")
                onClicked: --page.presetIndex
            }
            Label {
                width: parent.width - 80; height: 34; horizontalAlignment: Text.AlignHCenter
                text: page.presets[page.presetIndex]?.name || ""
            }
            Action {
                icon: "arrow"; idle: Theme.raised; enabled: page.presetIndex + 1 < page.presets.length
                description: Prefs.tr("Следующая тема", "Next theme")
                onClicked: ++page.presetIndex
            }
        }
        Note {
            color: Profiles.error ? Theme.rose : Theme.text
            text: page.scope === "preset" && !Profiles.busy && !Profiles.error && !Profiles.done
                ? Prefs.tr("Создайте копию одной темы, затем нажмите «Экспорт ZIP».",
                           "Create a copy of one theme, then choose Export ZIP.") : page.summary()
        }
        Row {
            width: parent.width; spacing: 8
            Action {
                width: Math.floor((parent.width - 8) / 2); height: 42
                icon: "archive"; label: Prefs.tr("Создать копию", "Create backup")
                idle: Theme.shadow; ink: Theme.ivory
                enabled: !Profiles.busy && (page.scope !== "preset" || !!page.presets[page.presetIndex])
                onClicked: Profiles.request("create", page.scope === "preset" ? ["preset", page.presets[page.presetIndex].name] : [page.scope])
            }
            Action {
                width: Math.floor((parent.width - 8) / 2); height: 42
                icon: "folder"; label: Prefs.tr("Импорт ZIP", "Import ZIP")
                idle: Theme.raised; enabled: !Profiles.busy && !!Profiles.home
                onClicked: page.picker = "import"
            }
        }
        Heading {
            width: parent.width; text: Prefs.tr("История снимков", "Snapshot history")
            hint: String(Profiles.items.length).padStart(2, "0")
        }
        Rectangle {
            width: parent.width; height: Profiles.items.length > 2 ? 171 : 116
            color: Theme.layer; border.color: Theme.edge; radius: 3; topRightRadius: 9
            ListView {
                id: list
                anchors { fill: parent; margins: 6; rightMargin: 12 }
                clip: true; spacing: 3
                boundsBehavior: Flickable.StopAtBounds
                model: Profiles.items
                currentIndex: Profiles.items.findIndex(item => item.path === Profiles.selected)
                onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: Hit {
                    id: copy
                    required property var modelData
                    readonly property string date: Qt.formatDateTime(new Date(modelData.time), "dd.MM.yyyy   HH:mm:ss")
                    width: list.width; height: 51
                    selected: Profiles.selected === modelData.path
                    enabled: !Profiles.busy
                    description: page.kind(modelData.kind) + " " + date
                    onClicked: Profiles.selected = modelData.path
                    Rectangle {
                        x: 1; y: 6; width: 2; height: 39; color: Theme.rose; visible: copy.selected
                    }
                    Label {
                        x: 12; y: 5; width: parent.width - 115
                        text: page.kind(copy.modelData.kind); font.pixelSize: 13; font.weight: Font.DemiBold
                        color: copy.selected ? Theme.ivory : Theme.text
                    }
                    Meta {
                        x: 12; y: 26; width: parent.width - 96
                        text: copy.date; color: copy.selected ? Theme.rose : Theme.muted; font.pixelSize: 11
                    }
                    Meta {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: copy.modelData.size < 1048576 ? Math.ceil(copy.modelData.size / 1024) + " KiB"
                              : (copy.modelData.size / 1048576).toFixed(1) + " MiB"
                        color: Theme.muted
                    }
                }
            }
            ScrollMark { anchors { top: list.top; bottom: list.bottom; right: parent.right; rightMargin: 4 } view: list }
            Column {
                spacing: 10
                anchors.centerIn: parent
                visible: !list.count
                Icon { name: "archive"; size: 29; ink: Theme.rose; anchors.horizontalCenter: parent.horizontalCenter }
                Label { text: Prefs.tr("Локальных копий пока нет", "No local backups yet"); color: Theme.muted; font.pixelSize: 13 }
            }
        }
        Row {
            visible: !!Profiles.selected
            width: parent.width; spacing: 8
            Action {
                width: Math.floor((parent.width - 8) / 2); height: 40; idle: Theme.raised
                label: Prefs.tr("Экспорт ZIP", "Export ZIP"); icon: "folder"
                enabled: !Profiles.busy
                onClicked: page.picker = "export"
            }
            Action {
                width: Math.floor((parent.width - 8) / 2); height: 40; idle: Theme.raised
                label: Prefs.tr("Восстановить…", "Restore…"); icon: "update"
                enabled: !Profiles.busy
                onClicked: Profiles.request("inspect", [Profiles.selected])
            }
        }
        Note {
            font.pixelSize: 12
            wrapMode: Text.WrapAnywhere
            text: Profiles.done === "export" ? Profiles.exported
                : Prefs.preview ? Prefs.tr("Временные копии и экспорт исчезнут при выходе из предпросмотра.",
                        "Preview backups and exports are temporary and disappear on exit.")
                  : Prefs.tr("Хранилище   ", "Storage   ") + "~/.local/state/kuon/backups"
        }
    }

    Column {
        visible: !!page.review
        width: parent.width; spacing: 12
        Heading { width: parent.width; text: Prefs.tr("Копия проверена", "Backup verified"); hint: "SHA-256" }
        Meta {
            width: parent.width; elide: Text.ElideMiddle
            color: Theme.rose; text: page.review?.path?.split("/").pop() || ""
        }
        Note {
            visible: !page.review?.preset
            text: Prefs.tr("Файлы настроек  ", "Settings files  ") + (page.review?.settings || 0)
                + Prefs.tr("   /   Файлы обоев  ", "   /   Wallpaper files  ") + (page.review?.images || 0)
                + Prefs.tr("   /   Язык  ", "   /   Language  ") + (page.review?.language || "").toUpperCase()
            color: Theme.text
        }
        Loader {
            width: parent.width; active: !!page.review && !page.review.preset; visible: active
            sourceComponent: ProfileReview { review: page.review }
        }
        Loader {
            width: parent.width; active: !!page.review?.theme; visible: active
            sourceComponent: Rectangle {
                id: sample
                readonly property var look: page.review?.theme || ({})
                implicitHeight: 102
                color: look.canvas || Theme.layer
                border.color: look.accent || Theme.edge
                border.width: look.stroke ?? 1
                topRightRadius: look.rounding || 0
                Label {
                    x: 14; y: 9; width: parent.width - 28; height: 33
                    text: page.review?.preset || ""; font.weight: Font.DemiBold; font.pixelSize: 22
                    color: sample.look.ink || Theme.ivory
                }
                Meta {
                    x: 14; y: 44; width: parent.width - 28; height: 20
                    text: Theme.paletteTitle(sample.look.palette || "archive") + "   /   " + (sample.look.accent || "").toUpperCase()
                    color: sample.look.accent || Theme.rose
                }
                Label {
                    x: 14; y: 67; width: parent.width - 28; height: 22; font.pixelSize: 13
                    text: Prefs.tr("Панель ", "Panel ") + sample.look.height + " px   ·   " +
                          Prefs.tr("Нимб ", "Nimb ") + sample.look.nimbWidth + " × " + sample.look.nimbHeight + " px   ·   " +
                          Prefs.tr("Скорость ", "Speed ") + sample.look.speed + "%"
                    color: sample.look.ink || Theme.ivory
                }
            }
        }
        Note {
            visible: !!page.review?.startup?.length
            text: Prefs.tr("Автозапуск при следующем входе   ", "Startup on next login   ") + (page.review?.startup || []).join(", ")
            wrapMode: Text.WrapAnywhere
        }
        Note {
            visible: !!page.review?.skipWin
            text: Prefs.tr("Доступ к клавиатуре не переносится. Жесты Win можно включить в «Сочетаниях».",
                    "Keyboard access is local. Enable Win gestures under Shortcuts.")
        }
        Rectangle { width: parent.width; height: 1; color: Theme.line }
        Note {
            color: Theme.ivory
            text: page.review?.preset ? Prefs.tr("Добавить в «Мои темы»? Текущее оформление сохранится.", "Add to My themes? Your active theme will stay as it is.")
                : page.review?.partial ? Prefs.tr("Применить эти настройки? Сначала KUON сохранит полную локальную копию. Остальные параметры сохранятся.",
                "Apply these settings? KUON creates a full local backup first and keeps your other preferences.")
                : Prefs.tr("Заменить текущие настройки профиля? KUON сначала сохранит копию для возврата. Ваши прежние обои останутся на диске.",
                "Replace your current settings? KUON will first save a recovery copy. Existing wallpaper files will be kept.")
        }
        Action {
            width: parent.width; height: 40; idle: Theme.raised
            visible: page.review && !page.review.local
            label: Prefs.tr("Только добавить копию", "Import without restoring")
            icon: "archive"
            onClicked: Profiles.confirm("import")
        }
        Row {
            width: parent.width; spacing: 8
            Action {
                width: Math.floor((parent.width - 8) * .38); height: 41; idle: Theme.raised
                label: Prefs.tr("Отмена", "Cancel")
                onClicked: Profiles.review = null
            }
            Action {
                width: Math.floor((parent.width - 8) * .62); height: 41
                label: page.review?.preset ? Prefs.tr("Добавить тему", "Add theme") : page.review?.partial ? Prefs.tr("Применить", "Apply") : Prefs.tr("Заменить профиль", "Replace profile"); icon: "check"
                idle: Theme.shadow; ink: Theme.ivory
                onClicked: Profiles.confirm("restore")
            }
        }
    }
}
