import QtQuick
import Quickshell.Io
import "../components"
import "../theme"
import "../services"

Item {
    id: updates
    implicitHeight: 420
    Component.onCompleted: if (visible && !Prefs.preview && !busy) request("status")
    readonly property string repository: "https://github.com/mays1r/KUON"
    property string operation: ""
    property string problem: ""
    property string detail: ""
    property var latest: null
    property string installed: Prefs.version
    property string previous: ""
    property string backup: ""
    property bool confirming: false
    readonly property bool pending: installed !== Prefs.version
    readonly property bool busy: process.running
    readonly property bool available: !!latest?.newer && !pending && !Prefs.preview
    function request(action) {
        if (busy || (Prefs.preview && action !== "check")) return;
        if (action === "rollback" && !confirming) {
            confirming = true;
            return;
        }
        confirming = false;
        operation = action;
        problem = "";
        detail = "";
        const args = ["/usr/bin/python3", "-IB", Prefs.base + "/lib/updates.py", action];
        if (action === "install") args.push(latest.tag, latest.sha);
        if (action === "rollback") args.push(backup);
        process.exec(args);
    }
    function status() {
        if (busy && operation !== "status") {
            if (operation === "check") return Prefs.tr("Проверяем релиз и коммит…", "Checking the release and commit…");
            if (operation === "rollback") return Prefs.tr("Восстановление…", "Restoring files…");
            return Prefs.tr("Загрузка и проверка файлов…", "Downloading and verifying files…");
        }
        if (problem) {
            const messages = {
                dependency: Prefs.tr("Проверьте зависимости", "Check dependencies"),
                space: Prefs.tr("Недостаточно места на диске", "Not enough disk space"),
                network: Prefs.tr("GitHub недоступен. Проверьте сеть и повторите попытку.", "GitHub is unavailable. Check the network and retry."),
                integrity: Prefs.tr("Релиз не прошёл проверку. Установка отменена.", "Release verification failed. Installation cancelled."),
                changed: Prefs.tr("Версия изменилась. Проверьте ещё раз.", "Version changed. Check again."),
                busy: Prefs.tr("Установщик занят. Повторите позже.", "Installer busy. Try again later."),
                notInstalled: Prefs.tr("Откройте установленный сеанс KUON.", "Sign in to the installed KUON session."),
                recovery: Prefs.tr("Не удалось восстановить часть файлов.", "Some files could not be restored."),
                write: Prefs.tr("Ошибка доступа к файлам.", "Could not access files.")
            };
            return (messages[problem] || Prefs.tr("Действие отменено.", "Action cancelled.")) + (detail ? "  " + detail : "");
        }
        if (confirming) return Prefs.tr("Восстановить KUON ", "Restore KUON ") + previous + "?";
        if (pending) return Prefs.tr("Установлена ", "Installed ") + installed
            + Prefs.tr(". Выйдите и войдите в KUON, когда будете готовы.", ". Sign out and back into KUON when ready.");
        if (Prefs.preview) return Prefs.tr("В предпросмотре доступна только проверка.", "Preview can only check for updates.");
        if (!latest) return Prefs.tr("Проверка выполняется по запросу.", "Check for updates on demand.");
        return latest.newer ? Prefs.tr("Доступно обновление", "An update is available")
                            : Prefs.tr("Обновлений нет", "Up to date");
    }
    onVisibleChanged: {
        confirming = false;
        if (visible && !Prefs.preview && !busy && !problem) request("status");
    }
    Process {
        id: process
        stdout: StdioCollector {
            onStreamFinished: {
                let result = {};
                try { result = JSON.parse(text); } catch (e) { updates.problem = "write"; return; }
                if (!result.ok) {
                    updates.problem = result.error;
                    updates.detail = result.detail || "";
                    if (updates.operation === "check") updates.latest = null;
                    return;
                }
                if (updates.operation === "check") {
                    updates.latest = result;
                } else {
                    updates.installed = result.installed || Prefs.version;
                    updates.previous = result.previous || "";
                    updates.backup = result.backup || "";
                    if (updates.operation !== "status") updates.latest = null;
                }
            }
        }
    }

    Heading {
        width: parent.width
        text: Prefs.tr("Обновления", "Updates")
        hint: Prefs.tr("Запущена ", "Running ") + Prefs.versionLabel + Prefs.tr("  ·  На диске ", "  ·  Installed ") + (Prefs.preview ? "—" : updates.installed)
    }
    Action {
        id: repositoryLink
        y: 39; width: parent.width
        icon: "globe"; label: updates.repository; hint: "↗"
        onClicked: Qt.openUrlExternally(updates.repository)
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: repositoryLink.bottom; topMargin: 6; bottom: stateBox.top; bottomMargin: 8 }
        color: Theme.layer; border.color: Theme.edge; radius: 3; topRightRadius: 12
        Label {
            id: header
            anchors { top: parent.top; topMargin: 12; left: parent.left; leftMargin: 12 }
            font.pixelSize: 14; font.weight: Font.DemiBold
            text: Prefs.tr("Стабильная версия", "Stable version") + "   " + (updates.latest?.tag || "—")
        }
        Meta {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: header.verticalCenter }
            text: updates.latest?.sha.slice(0, 10) || ""
            color: Theme.rose
        }
        Flickable {
            id: area
            clip: true
            anchors { top: header.bottom; topMargin: 9; left: header.left; right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 10 }
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: body.implicitHeight
            Label {
                id: body
                width: area.width
                font.pixelSize: 12
                lineHeight: 1.18
                wrapMode: Text.Wrap
                color: Theme.muted
                text: updates.latest?.notes || (updates.latest
                    ? Prefs.tr("Описание отсутствует.", "No release notes.")
                    : Prefs.tr("Изменения появятся после проверки GitHub Releases. Личные файлы остаются в профиле KUON.",
                               "Check GitHub Releases to see the changes. Personal files stay in your KUON profile."))
                onTextChanged: area.contentY = 0
            }
        }
        ScrollMark { anchors { top: area.top; bottom: area.bottom; left: area.right; leftMargin: 6 } view: area }
    }
    Flickable {
        id: stateBox
        anchors { bottom: buttons.top; bottomMargin: 7; left: parent.left; right: parent.right }
        height: 43
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: note.implicitHeight
        Label {
            id: note
            width: stateBox.width
            wrapMode: Text.Wrap
            font.pixelSize: 12
            color: updates.problem || updates.pending ? Theme.rose : Theme.ivory
            text: updates.status()
            onTextChanged: stateBox.contentY = 0
        }
    }
    Row {
        id: buttons
        height: 38
        anchors { left: parent.left; bottom: parent.bottom }
        spacing: 8
        Action {
            label: updates.confirming ? Prefs.tr("Отмена", "Cancel") : Prefs.tr("Проверить", "Check")
            icon: updates.confirming ? "close" : "update"
            height: 38; width: 132; idle: Theme.raised
            enabled: !updates.busy
            onClicked: {
                if (updates.confirming) updates.confirming = false;
                else updates.request("check");
            }
        }
        Action {
            visible: !updates.confirming && !Prefs.preview && !updates.pending
            label: Prefs.tr("Обновить", "Update")
            height: 38; width: 130; icon: "arrow"; idle: Theme.shadow; ink: Theme.ivory
            enabled: updates.available && !updates.busy
            onClicked: updates.request("install")
        }
        Action {
            visible: !Prefs.preview && !!updates.backup
            label: updates.confirming ? Prefs.tr("Подтвердить откат", "Confirm rollback")
                                      : Prefs.tr("Откат ", "Restore ") + updates.previous
            height: 38; width: 174
            enabled: !updates.busy
            ink: Theme.rose; border.color: Theme.line
            onClicked: updates.request("rollback")
        }
    }
}
