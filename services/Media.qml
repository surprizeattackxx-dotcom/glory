pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// The player that matters right now: a playing one if any, otherwise the most recent.
Singleton {
    id: root
    readonly property var players: Mpris.players.values
    readonly property var player: {
        // prefer real music (has an artist) over a playing video tab
        const p = players
        const playing = p.filter(x => x.playbackState === MprisPlaybackState.Playing)
        return playing.find(x => (x.trackArtist ?? "") !== "") ?? playing[0] ?? p.find(x => (x.trackArtist ?? "") !== "") ?? p[0] ?? null
    }
    // Conduit's mpv has no MPRIS; scripts/mpvbridge.py reads its IPC socket (title, pause, time, poster) and takes seek/pause commands.
    property var mpv: ({ none: true })
    readonly property bool mpvActive: !mpv.none && (mpv.title ?? "") !== ""
    readonly property bool mprisPlaying: player?.playbackState === MprisPlaybackState.Playing
    // music over a video, otherwise whichever is playing, otherwise mpv only when nothing else is there
    readonly property bool useMpv: mpvActive && !(mprisPlaying && (player.trackArtist ?? "") !== "") && (!mpv.paused || !player)
    readonly property bool active: useMpv || (player !== null && (player.trackTitle ?? "") !== "")
    readonly property bool playing: useMpv ? !mpv.paused : mprisPlaying
    readonly property string title: useMpv ? mpv.title : (player?.trackTitle ?? "")
    readonly property string artist: useMpv ? "Conduit" : (player?.trackArtist ?? "")
    readonly property string art: useMpv ? mpv.art : (player?.trackArtUrl ?? "")
    readonly property real length: useMpv ? mpv.dur : (player?.length ?? 0)
    readonly property real position: useMpv ? mpv.pos : (player?.position ?? 0)

    // MPRIS doesn't push position; tick it only while something plays
    Timer {
        interval: 500
        running: root.playing && !root.useMpv && root.player?.positionSupported
        repeat: true
        onTriggered: root.player.positionChanged()
    }
    readonly property bool canSeek: useMpv ? mpv.dur > 0 : (player?.canSeek ?? false)
    function seekTo(sec) { if (useMpv) send({ cmd: "seek", value: Math.max(0, sec) }); else if (player && canSeek) player.position = Math.max(0, sec) }
    function seek(frac) { if (canSeek && length > 0) seekTo(Math.max(0, Math.min(1, frac)) * length) }
    function fmt(sec) { sec = Math.max(0, Math.round(sec)); return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0") }
    function toggle() { if (useMpv) send({ cmd: "toggle" }); else player?.togglePlaying() }
    function next() { if (!useMpv) player?.next() }
    function previous() { if (!useMpv) player?.previous() }

    function send(o) { bridge.write(JSON.stringify(o) + "\n") }
    Process {
        id: bridge
        running: true
        stdinEnabled: true
        command: ["python3", Quickshell.shellPath("scripts/mpvbridge.py")]
        stdout: SplitParser { onRead: line => { try { root.mpv = JSON.parse(line) } catch (e) {} } }
        onExited: restart.start()
    }
    Timer { id: restart; interval: 5000; onTriggered: bridge.running = true }

    IpcHandler {
        target: "media"
        function toggle(): void { root.toggle() }
        function next(): void { root.next() }
        function previous(): void { root.previous() }
    }
}
