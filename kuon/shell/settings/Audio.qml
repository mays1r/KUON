pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../components"
import "../services"
import "../theme"

Column {
    id: page
    spacing: Ui.popup ? 10 : 16
    Component.onCompleted: Media.connectAudio()
    readonly property var nodeModel: Media.attached ? Pipewire.nodes : null
    readonly property var nodes: nodeModel?.values ?? []
    onNodesChanged: if (report) report.text = ""
    readonly property var source: Media.attached ? Pipewire.defaultAudioSource : null
    PwObjectTracker { objects: page.source ? [page.source] : [] }

    component AudioDevice: Column {
        id: control
        required property bool output
        readonly property var device: output ? Media.sink : page.source
        readonly property var audio: device?.ready ? device.audio : null
        readonly property var devices: page.nodes.filter(n => n.type === (output ? PwNodeType.AudioSink : PwNodeType.AudioSource))
        readonly property int volume: Math.round((audio?.volume ?? 0) * 100)
        readonly property string title: output ? Prefs.tr("Вывод", "Output") : Prefs.tr("Микрофон", "Microphone")
        property string problem: ""
        property int wanted: -1
        property int expected: -1
        property int silence: -1
        function setDefault(i) {
            const node = devices[i];
            if (!node || node === device) return;
            problem = "";
            wanted = node.id;
            expected = -1;
            silence = -1;
            if (output) Pipewire.preferredDefaultAudioSink = node;
            else Pipewire.preferredDefaultAudioSource = node;
            verify.restart();
        }
        function adjust(value) {
            if (!audio) return;
            problem = "";
            expected = value;
            if (output && value > 0) silence = 0;
            if (output) Media.setVolume(value);
            else audio.volume = value / 100;
            verify.restart();
        }
        Timer {
            id: verify
            interval: 1400
            onTriggered: {
                if (!control.audio || (control.wanted >= 0 && control.device?.id !== control.wanted)
                    || (control.expected >= 0 && Math.abs(control.volume - control.expected) > 2)
                    || (control.silence >= 0 && control.audio.muted !== !!control.silence))
                    control.problem = Prefs.tr("PipeWire не подтвердил изменение.", "PipeWire did not confirm the change.");
                control.wanted = control.silence = control.expected = -1;
            }
        }
        width: parent.width; spacing: 9
        Heading {
            width: parent.width
            text: control.title
            hint: !control.audio ? "—" : control.audio.muted ? Prefs.tr("ВЫКЛ", "MUTED") : control.volume + "%"
        }
        Action {
            visible: !Ui.popup && !control.device && control.devices.length === 1
            width: parent.width; idle: Theme.raised; icon: "check"
            label: Prefs.tr("Выбрать ", "Use ") + (control.devices[0]?.description || control.devices[0]?.name || control.title)
            onClicked: control.setDefault(0)
        }
        Picker {
            visible: !Ui.popup && control.devices.length > 1
            title: Prefs.tr("Основное устройство", "Default device")
            labels: control.devices.map(n => n.description || n.nickname || n.name)
            index: control.devices.indexOf(control.device)
            onChange: i => control.setDefault(i)
        }
        Note {
            visible: Ui.popup || (control.device ? control.devices.length < 2 || !control.audio : !control.devices.length)
            text: control.device && !control.audio ? Prefs.tr("Устройство не предоставляет регулятор громкости.", "No volume control on this device.")
                : control.device?.description || control.device?.name
                || (control.output ? Prefs.tr("Нет доступного выхода", "No output available")
                                   : Prefs.tr("Нет устройства ввода", "No input available"))
        }
        Row {
            width: parent.width; height: 55; spacing: 12
            visible: !!control.audio
            Action {
                icon: control.audio?.muted ? "mute" : control.output ? "sound" : "wave"
                width: 43; height: 43
                selected: !!control.audio?.muted; idle: Theme.raised
                description: control.audio?.muted ? Prefs.tr("Включить", "Unmute") : Prefs.tr("Отключить", "Mute")
                onClicked: {
                    if (!control.audio) return;
                    control.silence = control.audio.muted ? 0 : 1;
                    control.audio.muted = !!control.silence;
                    control.problem = "";
                    verify.restart();
                }
            }
            RangeBar {
                label: Prefs.tr("Громкость", "Volume")
                displayValue: control.volume + "%"
                width: parent.width - 59; height: 53
                from: 0; to: 100; step: 5; value: Math.min(100, control.volume)
                onMoved: v => control.adjust(v)
            }
        }
        Note { visible: !!text; text: control.problem; color: Theme.rose }
    }
    AudioDevice { output: true }
    AudioDevice { output: false }
    Note {
        visible: Prefs.preview || !Media.attached || !Pipewire.ready
        text: Prefs.preview ? Prefs.tr("Предпросмотр изолирован от звука основной системы.", "Preview is isolated from host audio.")
                            : Prefs.tr("Проверьте PipeWire и WirePlumber.", "Check PipeWire and WirePlumber.")
    }
    Action {
        visible: !Ui.popup
        enabled: !diagnostics.running
        icon: "wave"; idle: Theme.raised
        label: diagnostics.running ? Prefs.tr("Проверка…", "Checking…") : Prefs.tr("Проверить звук", "Check audio")
        onClicked: {
            report.text = "";
            Media.connectAudio();
            diagnostics.running = true;
        }
    }
    Note { id: report; visible: !!text && !Ui.popup }
    Process {
        id: diagnostics
        command: ["/usr/bin/python3", "-IB", Prefs.base + "/lib/audio_check.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                const data = JSON.parse(text || "{}");
                if (data.online) Media.connectAudio();
                const yes = Prefs.tr("да", "yes"), no = Prefs.tr("нет", "no");
                function flag(value) { return value == null ? "—" : value ? yes : no; }
                function service(state) {
                    if (!Prefs.ru) return state;
                    return ({active:"активна", inactive:"неактивна", failed:"ошибка",
                             activating:"запускается", deactivating:"останавливается"})[state] || state;
                }
                const services = Object.entries(data.services || {}).map(pair => pair[0] + " " + service(pair[1])).join("  ·  ");
                report.text = "PipeWire " + flag(data.online) + "  ·  WirePlumber " + flag(data.policy)
                    + "\n" + Prefs.tr("Выходы ", "Outputs ") + (data.sinks ?? "—")
                    + "  ·  " + Prefs.tr("Входы ", "Inputs ") + (data.sources ?? "—")
                    + "\n" + Prefs.tr("Чтение громкости через wpctl", "Volume readback via wpctl")
                    + "  ·  " + Prefs.tr("выход ", "output ") + flag(data.sinkControl)
                    + "  ·  " + Prefs.tr("вход ", "input ") + flag(data.sourceControl)
                    + (services ? "\n" + services : "");
            }
        }
    }
}
