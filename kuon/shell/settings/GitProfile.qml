pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../theme"
import "../services"

Column {
    id: git
    spacing: 11
    property bool wallpaper: false
    readonly property var review: Profiles.review
    readonly property bool saving: review?.remote === "push"
    readonly property bool connected: !!Profiles.repo
    readonly property bool valid: /^[a-zA-Z0-9][a-zA-Z0-9-]{0,38}\/[a-zA-Z0-9_.-]{1,100}$/.test(repository.text.trim())
    function connectRepo() {
        if (valid && !Prefs.preview && !connected) Profiles.request("link", [repository.text.trim()]);
    }
    function message() {
        if (Profiles.busy) return Prefs.tr("Проверяем профиль и доступ…", "Checking the profile and access…");
        if (Profiles.error) {
            const errors = {
                gh: Prefs.tr("Для GitHub нужен пакет github-cli (gh). Локальные копии работают без него.",
                    "Install github-cli (gh) for GitHub. Local backups work without it."),
                auth: Prefs.tr("Войдите в GitHub через gh auth login на этом устройстве.", "Sign in to GitHub with gh auth login on this device."),
                denied: Prefs.tr("Нет доступа к репозиторию. Проверьте имя, аккаунт и права на содержимое.",
                    "Access denied. Check the name, account and contents permissions."),
                repo: Prefs.tr("Укажите владельца и имя репозитория.", "Enter the owner and repository name."),
                private: Prefs.tr("Нужен собственный приватный репозиторий с правом записи, без форка и архивации.",
                    "Use your own private, writable repository. Forks and archived repositories are excluded."),
                conflict: Prefs.tr("Репозиторий или профиль изменился. Сравните версии заново перед продолжением.",
                    "Repository or profile changed. Review the versions again before continuing."),
                missing: Prefs.tr("Файла kuon-profile.zip ещё нет.", "No kuon-profile.zip yet."),
                network: Prefs.tr("Не удалось подтвердить операцию. Проверьте сеть и состояние файла на GitHub.",
                    "Could not confirm the operation. Check the connection and the file on GitHub."),
                remoteSize: Prefs.tr("Архив слишком велик. Лимит изображения — 32 МиБ.", "Archive too large. Images are limited to 32 MiB."),
                changed: Prefs.tr("Профиль изменился. Проверьте его заново.", "Profile changed. Check it again."),
                recovery: Prefs.tr("Откат не завершён. Проверьте локальную копию.", "Rollback incomplete. Check the local backup."),
                config: Prefs.tr("Niri отклонил настройки. Выполнен откат.", "Niri rejected the settings. Changes rolled back."),
                space: Prefs.tr("Недостаточно места на диске.", "Not enough disk space."),
                busy: Prefs.tr("Профиль занят. Повторите позже.", "Profile is busy. Try again.")
            };
            return errors[Profiles.error] || Prefs.tr("Проверьте формат ZIP, версию профиля и доступ к файлам.",
                "Check the ZIP format, profile version and file access.");
        }
        switch (Profiles.done) {
        case "push": return Prefs.tr("Сохранено в приватном репозитории.", "Saved to your private repository.");
        case "pull": return Prefs.tr("Профиль восстановлен. Копия для возврата находится в локальной истории.",
                "Profile restored. A recovery copy is in local history.");
        case "link": return Prefs.tr("Доступ проверен. Данные ещё не отправлены.", "Access verified. Nothing has been sent.");
        case "unlink": return Prefs.tr("Связь удалена с устройства. Репозиторий не изменён.", "Disconnected on this device. Repository unchanged.");
        }
        return "";
    }

    Heading { width: parent.width; text: "GitHub"; hint: "PRIVATE  /  kuon-profile.zip" }
    Note {
        color: Theme.rose
        visible: Prefs.preview
        text: Prefs.tr("В предпросмотре сетевые операции профиля отключены.", "Profile network actions are disabled in preview.")
    }
    Note {
        visible: !git.review
        text: Prefs.tr("Только вручную, через GitHub CLI. KUON не хранит токены, не создаёт репозитории и не запускает код из них.",
            "Manual transfers only, via GitHub CLI. KUON stores no tokens, creates no repositories and runs no repository code.")
    }
    Note {
        visible: !!text && !git.review; text: git.message()
        color: Profiles.error ? Theme.rose : Theme.ivory
    }
    Column {
        width: parent.width; spacing: 10; visible: !git.connected
        Note {
            text: Prefs.tr("Войдите через gh auth login и укажите отдельный приватный репозиторий своего аккаунта.",
                "Sign in with gh auth login and choose a dedicated private repository you own.")
        }
        Field {
            id: repository
            width: parent.width
            hint: Prefs.tr("владелец/kuon-save", "owner/kuon-save")
            enabled: !Prefs.preview && !Profiles.busy
            input.maximumLength: 140
            onAccept: git.connectRepo()
            onDismissed: Ui.close()
        }
        Action {
            label: Prefs.tr("Проверить и подключить", "Verify and connect"); icon: "check"
            ink: Theme.ivory; idle: Theme.selected; height: 40
            enabled: !Prefs.preview && !Profiles.busy && git.valid
            onClicked: git.connectRepo()
        }
    }
    Column {
        width: parent.width; spacing: 10; visible: git.connected && !git.review
        Row {
            width: parent.width; spacing: 6
            Meta {
                width: parent.width - disconnect.width - 6; height: disconnect.height
                text: Profiles.repo; color: Theme.rose; elide: Text.ElideMiddle
            }
            Action {
                id: disconnect
                enabled: !Profiles.busy
                label: Prefs.tr("Отключить", "Disconnect"); idle: Theme.raised
                onClicked: { git.wallpaper = false; repository.text = ""; Profiles.request("unlink"); }
            }
        }
        Toggle {
            width: parent.width; enabled: !Profiles.busy
            checked: git.wallpaper
            title: Prefs.tr("Включить выбранные обои при переносе", "Include the selected wallpaper in transfers")
            onClicked: git.wallpaper = !checked
        }
        Note {
            text: Prefs.tr("Переносятся язык, оформление, сочетания, окна, панель, плагины и анимации. Разрешения, буфер обмена и списки приложений остаются на устройстве.",
                "Transfers include language, appearance, shortcuts, windows, panel, plugins and motion. Permissions, clipboard and app lists stay on this device.")
        }
        Row {
            width: parent.width; spacing: 8
            Action {
                width: (parent.width - 8) / 2; height: 40
                label: Prefs.tr("Сохранить…", "Save…"); icon: "save"; idle: Theme.raised
                enabled: !Profiles.busy
                onClicked: Profiles.request("push", [Profiles.repo, git.wallpaper ? "wallpaper" : "settings"])
            }
            Action {
                width: (parent.width - 8) / 2; height: 40
                label: Prefs.tr("Восстановить…", "Restore…"); icon: "update"; idle: Theme.raised
                enabled: !Profiles.busy
                onClicked: Profiles.request("pull", [Profiles.repo, git.wallpaper ? "wallpaper" : "settings"])
            }
        }
    }
    Loader {
        width: parent.width; active: !!git.review; visible: active
        sourceComponent: Column {
            spacing: 11
            Note {
                color: Theme.ivory; font.weight: Font.Bold
                text: (git.saving ? Prefs.tr("Сохранить в ", "Save to ") : Prefs.tr("Восстановить из ", "Restore from "))
                    + git.review.repo + (git.review.sha ? "   ·   " + git.review.sha.slice(0, 8) : "")
            }
            ProfileReview { width: parent.width; review: git.review }
            Note {
                color: Theme.ivory
                text: git.saving ? Prefs.tr("После подтверждения KUON запишет ZIP в основную ветку. Старые версии файла останутся в истории Git.",
                    "Confirm to write the ZIP to the default branch. Older versions remain in Git history.")
                    : Prefs.tr("KUON сохранит полную локальную копию перед применением настроек.", "KUON will save a full local backup before applying settings.")
            }
            Note {
                visible: git.saving && git.review.values.wallpaper === "custom"
                color: Theme.rose
                text: Prefs.tr("В архив попадёт исходное изображение вместе с его метаданными.", "The original image and its metadata will be included.")
            }
            Note {
                visible: git.review.hadWallpaper && git.review.scope === "settings"
                text: git.saving ? Prefs.tr("Новый архив заменит предыдущий и не будет содержать его обои.", "The replacement archive will omit the previous wallpaper.")
                    : Prefs.tr("Ваши обои останутся без изменений.", "Your current wallpaper will stay unchanged.")
            }
            Row {
                width: parent.width; spacing: 8
                Action {
                    width: (parent.width - 8) * .38; height: 42; idle: Theme.raised
                    label: Prefs.tr("Отмена", "Cancel"); onClicked: Profiles.review = null
                }
                Action {
                    width: (parent.width - 8) * .62; height: 42; icon: "check"; idle: Theme.selected
                    label: git.saving ? Prefs.tr("Отправить ZIP", "Send ZIP") : Prefs.tr("Применить профиль", "Apply profile")
                    enabled: !Profiles.busy
                    onClicked: { git.wallpaper = false; Profiles.confirm(git.review.remote); }
                }
            }
        }
    }
}
