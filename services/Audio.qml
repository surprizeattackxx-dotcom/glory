pragma Singleton
import QtQuick
import Quickshell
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
    readonly property real micVolume: source?.audio?.volume ?? 0
    function toggleMic() { if (source?.audio) source.audio.muted = !source.audio.muted }
    function setMic(v) { if (source?.audio) { source.audio.muted = false; source.audio.volume = Math.max(0, Math.min(1.5, v)) } }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() { root.bumped(root.volume, root.muted) }
        function onMutedChanged() { root.bumped(root.volume, root.muted) }
    }
    readonly property string glyph: muted || volume <= 0.001 ? "\uf6a9" : volume < 0.34 ? "\uf026" : volume < 0.67 ? "\uf027" : "\uf028"
}
