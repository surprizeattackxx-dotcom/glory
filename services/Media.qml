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
    readonly property bool active: player !== null && (player.trackTitle ?? "") !== ""
    readonly property bool playing: player?.playbackState === MprisPlaybackState.Playing
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property real length: player?.length ?? 0
    readonly property real position: player?.position ?? 0

    // MPRIS doesn't push position; tick it only while something plays
    Timer {
        interval: 500
        running: root.playing && root.player?.positionSupported
        repeat: true
        onTriggered: root.player.positionChanged()
    }
    readonly property bool canSeek: player?.canSeek ?? false
    function seek(frac) { if (player && canSeek && length > 0) player.position = Math.max(0, Math.min(1, frac)) * length }
    function fmt(sec) { sec = Math.max(0, Math.round(sec)); return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0") }
    function toggle() { player?.togglePlaying() }
    function next() { player?.next() }
    function previous() { player?.previous() }

    IpcHandler {
        target: "media"
        function toggle(): void { root.toggle() }
        function next(): void { root.next() }
        function previous(): void { root.previous() }
    }
}
