import Quickshell.Io

IpcHandler {
    target: "kuon"
    function start(): void { Ui.toggle("start"); }
    function search(): void { Ui.toggle("search"); }
    function settings(): void { Ui.toggle("settings"); }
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
            view: Ui.view, output: Ui.output, applications: Apps.all.length,
            workspaces: Niri.spaces.length, windows: Niri.windows.length, niri: Niri.ready,
            lang: Prefs.data.language, motion: Prefs.motion, wallpaper: Prefs.wallpaper,
            profileError: Prefs.error, audio: !!Media.audio, volume: Media.volume,
            muted: Media.muted, player: !!Media.player, playing: !!Media.player?.isPlaying,
            light: !!SystemInfo.light, bindings: SystemInfo.keys.length, controls: Prefs.controls
        });
    }
}
