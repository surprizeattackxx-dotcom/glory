pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Hyprland
import qs.core

// Detects active Discord / Vesktop voice calls natively via PipeWire audio streams.
Singleton {
    id: root

    property bool fake: false           // test hook
    readonly property bool inCall: fake || realCall
    readonly property bool realCall: {
        const nodes = Pipewire.nodes.values
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i]
            if (!n || !n.isStream || !n.audio) continue
            const p = n.properties ?? ({})
            const app = String(p["application.name"] ?? p["node.name"] ?? n.name ?? n.description ?? "")
            const media = String(p["media.class"] ?? "")
            // Discord voice opens a Stream/Input/Audio (mic capture) or WEBRTC VoiceEngine stream
            if (/discord|vesktop|equibop|webrtc voiceengine/i.test(app) && /Input|Capture/i.test(media))
                return true
        }
        return false
    }

    property int elapsedSec: 0
    onInCallChanged: if (!inCall) elapsedSec = 0

    Timer {
        interval: 1000
        running: root.inCall
        repeat: true
        onTriggered: root.elapsedSec++
    }

    readonly property string elapsedText: {
        const m = Math.floor(elapsedSec / 60)
        const s = elapsedSec % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    function focusDiscord() {
        const tops = Hyprland.toplevels.values
        for (let i = 0; i < tops.length; i++) {
            const t = tops[i]
            const cls = String(t.lastIpcObject?.class ?? t.wayland?.appId ?? "")
            const addr = t.lastIpcObject?.address ?? ""
            if (addr && /discord|vesktop|equibop/i.test(cls)) {
                Hyprland.dispatch("hl.dsp.focus({ window = 'address:" + addr + "' })")
                return
            }
        }
    }

    IpcHandler {
        target: "discordcall"
        function fake(on: bool): void { root.fake = on }
        function state(): string { return JSON.stringify({ inCall: root.inCall, fake: root.fake }) }
    }
}
