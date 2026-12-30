pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Pipewire
import "../components"
import "../services"
import "../theme"

Column {
    id: page
    spacing: Ui.popup ? 10 : 16
    readonly property var nodeModel: Pipewire.nodes
    readonly property var nodes: nodeModel.values
    readonly property var source: Pipewire.defaultAudioSource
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
        Picker {
            visible: !Ui.popup && control.devices.length > 1
            title: Prefs.tr("Основное устройство", "Default device")
            labels: control.devices.map(n => n.description || n.nickname || n.name)
            index: control.devices.indexOf(control.device)
            onChange: i => control.setDefault(i)
        }
        Note {
            visible: Ui.popup || control.devices.length < 2 || !control.audio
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
        visible: Prefs.preview || !Pipewire.ready
        text: Prefs.preview ? Prefs.tr("Предпросмотр изолирован от звука основной системы.", "Preview is isolated from host audio.")
                            : Prefs.tr("Проверьте PipeWire и WirePlumber.", "Check PipeWire and WirePlumber.")
    }
}
