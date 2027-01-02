import Quickshell.Io
import "../theme"

IpcHandler {
    target: "kuon"
    function start(): void { Ui.toggle("start"); }
    function win(): void { WinKey.nativeRelease(); }
    function search(): void { Ui.toggle("search"); }
    function settings(): void { Ui.toggle("settings"); }
    function files(): void { Apps.openDefault("files"); }
    function clipboard(): void { Ui.toggle("clipboard"); }
    function capture(): void { Ui.capture(); }
    function browser(): void { Apps.browser(); }
    function keys(): void { Ui.toggle("keys"); }
    function nimb(): void { Ui.toggle("nimb"); }
    function close(): void { Ui.close(); }
    function louder(): void { Media.setVolume(Media.volume + 5); }
    function quieter(): void { Media.setVolume(Media.volume - 5); }
    function mute(): void { Media.mute(); }
    function prev(): void { Media.previous(); }
    function next(): void { Media.next(); }
    function play(): void { Media.play(); }
    function brighter(): void {
        if (SystemInfo.light) SystemInfo.setBrightness(SystemInfo.light.value + 5);
    }
    function dimmer(): void {
        if (SystemInfo.light) SystemInfo.setBrightness(SystemInfo.light.value - 5);
    }
    function status(): string {
        return JSON.stringify({
            view: Ui.view, capture: Ui.capturePhase, output: Ui.output, applications: Apps.all.length,
            workspaces: Niri.spaces.length, windows: Niri.windows.length, niri: Niri.ready,
            lang: Prefs.data.language, motion: Prefs.motion, wallpaper: Prefs.wallpaper,
            page: Ui.route, compact: Prefs.compactStart, listStart: Prefs.desktop.listStart,
            settingsKey: Prefs.settingsShortcut, windowMotion: Prefs.desktop.windowMotion,
            palette: Theme.palette, accent: Theme.accent, gaps: Prefs.desktop.gaps, panelHeight: Prefs.panelHeight,
            saving: Personal.busy, preferenceError: Personal.failed, favorites: Apps.favorites.length,
            profileError: Prefs.error, audio: !!Media.audio, volume: Media.volume,
            muted: Media.muted, player: !!Media.player, playing: !!Media.player?.isPlaying,
            light: !!SystemInfo.light, bindings: SystemInfo.keys.length, controls: Prefs.controls,
            visibleSpaces: Niri.panelSpaces(Niri.focusedOutput, Prefs.desktop.occupiedOnly).map(s => s.idx),
            clipboard: {enabled: ClipHistory.enabled, paused: ClipHistory.paused, ready: ClipHistory.ready,
                        count: ClipHistory.entries.length, pins: ClipHistory.entries.filter(e => e.pinned).length},
            plugins: Extensions.status(), nimbDetail: Ui.nimbDetail,
            winMode: Prefs.desktop.winMode, winStatus: WinKey.status, winHelp: Ui.winHelp
        });
    }
}
