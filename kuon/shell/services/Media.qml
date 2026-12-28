pragma Singleton

import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property var playerModel: Mpris.players
    readonly property var players: playerModel.values
    readonly property var player: players.find(p => p.isPlaying) || players[0] || null
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.ready ? sink.audio : null
    readonly property bool muted: audio?.muted ?? false
    readonly property int volume: audio ? Math.round(audio.volume * 100) : 0
    readonly property string track: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist || player?.identity || ""

    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    function setVolume(pct) {
        if (!audio) return;
        audio.volume = Math.max(0, Math.min(1, pct / 100));
        if (muted && pct > 0)
            audio.muted = false;
    }

    function mute() { if (audio) audio.muted = !muted; }
    function previous() { if (player?.canGoPrevious) player.previous(); }
    function next() { if (player?.canGoNext) player.next(); }
    function play() { if (player?.canTogglePlaying) player.togglePlaying(); }
}
