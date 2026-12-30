import QtQuick
import Quickshell.Io
import "../services"

// Lifetime follows the owning Loader. EOF and SIGTERM release our BlueZ discovery.
Item {
    id: root
    required property string domain
    property var snapshot: ({})
    property bool ready: Prefs.preview
    property bool sending: false
    readonly property bool active: !!snapshot.available && !Prefs.preview && client.running
    readonly property bool busy: sending || !!snapshot.busy
    readonly property string error: {
        if (Prefs.preview) return Prefs.tr("В предпросмотре управление оборудованием отключено.", "Hardware controls are disabled in preview.");
        if (!ready) return Prefs.tr("Подключение к службе…", "Contacting service…");
        if (snapshot.error === "denied") return Prefs.tr("Служба отклонила запрос. Проверьте права доступа.", "Access denied by the system service.");
        if (snapshot.error === "auth") return Prefs.tr("Не удалось пройти проверку. Проверьте пароль и системный агент.", "Authentication failed. Check the password and system agent.");
        if (snapshot.error) return Prefs.tr("Операция не выполнена. Проверьте устройство и службу.", "Operation failed. Check the device and service.");
        return "";
    }
    visible: false
    function send(request) {
        if (!active || busy) return;
        sending = true;
        client.write(JSON.stringify(request) + "\n");
    }
    Process {
        id: client
        stdinEnabled: true
        command: ["/usr/bin/python3", "-IB", Prefs.base + "/lib/hardware.py", root.domain]
        running: !Prefs.preview
        stdout: SplitParser {
            onRead: line => {
                root.snapshot = JSON.parse(line);
                root.ready = true;
                root.sending = false;
            }
        }
        onExited: {
            root.ready = true;
            root.sending = false;
            root.snapshot = ({available:false, error:"failed"});
        }
    }
}
