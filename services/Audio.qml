pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Default output + input state, plus a bump signal for the OSD.
Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false
    signal bumped(real volume, bool muted)

    PwObjectTracker { objects: [root.sink, root.source] }

    function set(v) { if (sink?.audio) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1.5, v)) } }
    function step(d) { set(volume + d) }
    function toggleMute() { if (sink?.audio) sink.audio.muted = !sink.audio.muted }
    // Choose the output device. Changing only the default leaves any app that was once moved by hand
    // (its stream is pinned with a `target.object` entry) on the old device, so release those pins too:
    // every playing stream then follows the new default.
    function setSink(node) {
        if (!node) return
        Pipewire.preferredDefaultAudioSink = node                       // what the rest of the desktop reads
        Quickshell.execDetached(["wpctl", "set-default", String(node.id)])
        for (const n of Pipewire.nodes.values)
            if (n.isStream && n.isSink) Quickshell.execDetached(["pw-metadata", "-d", String(n.id), "target.object"])
    }
    IpcHandler { target: "audio"; function sink(name: string): string { const n = Pipewire.nodes.values.find(x => x.isSink && !x.isStream && x.name === name); if (!n) return "no such sink"; Audio.setSink(n); return "ok " + n.name } 
        function up(): void { root.step(0.05) }
        function down(): void { root.step(-0.05) }
        function mute(): void { root.toggleMute() }
        function micmute(): void { root.toggleMic() }
        function volume(v: real): void { root.set(v) }
    }
    readonly property real micVolume: source?.audio?.volume ?? 0
    function toggleMic() { if (source?.audio) source.audio.muted = !source.audio.muted }
    function setMic(v) { if (source?.audio) { source.audio.muted = false; source.audio.volume = Math.max(0, Math.min(1.5, v)) } }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() { root.bumped(root.volume, root.muted) }
        function onMutedChanged() { root.bumped(root.volume, root.muted) }
    }
    readonly property string glyph: muted || volume <= 0.001 ? "\ueee8" : volume < 0.34 ? "\uf026" : volume < 0.67 ? "\uf027" : "\uf028"
}
