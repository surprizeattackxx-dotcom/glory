pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.core

// System-wide parametric equalizer.
// A PipeWire filter-chain (10 biquads) runs as its own process (`pipewire -c ~/.cache/glory/eq.conf`)
// and appears as the sink "glory_eq". While engaged it is the default output and forwards to the real
// device (`targetName`); disengaging puts the real device back as the default. Gains are baked into the
// config at start and changed live with `pw-cli s <node> Props` afterwards (verified: +/-9 dB at the band).
Singleton {
    id: root

    // ---- the bands ----
    readonly property var freqs: [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    readonly property var kinds: ["lowshelf", "peaking", "peaking", "peaking", "peaking", "peaking", "peaking", "peaking", "peaking", "highshelf"]
    property var gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var qv: [0.7, 1, 1, 1, 1, 1, 1, 1, 1, 0.7]
    property string preset: "Flat"
    property bool enabled: false
    property bool autoHeadroom: true            // lower the input so boosts never clip
    property string targetName: ""              // the real output device the EQ plays to
    property bool viewing: false                // the tuner panel is open: run the spectrum
    property var spec: new Array(56).fill(0)
    readonly property int bars: 56

    readonly property var presets: ({
        "Flat":     [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        "Bass":     [6, 5, 3, 1, 0, 0, 0, 0, 0, 0],
        "Vocal":    [-2, -1, 0, 1, 3, 4, 3, 1, 0, -1],
        "Treble":   [0, 0, 0, 0, 0, 1, 2, 4, 5, 6],
        "Loudness": [5, 3, 0, -1, -1, 0, 1, 3, 4, 3],
        "Warm":     [2, 2, 1, 0, 0, -1, -2, -3, -4, -5],
        "V-Shape":  [5, 4, 2, 0, -2, -2, 0, 2, 4, 5]
    })

    // ---- the maths (RBJ biquads, the same family PipeWire's builtin filters use) ----
    function biquadDb(kind, f0, g, q, f) {
        const fs = 48000, A = Math.pow(10, g / 40), w0 = 2 * Math.PI * f0 / fs
        const c = Math.cos(w0), s = Math.sin(w0), al = s / (2 * q), sA = 2 * Math.sqrt(A) * al
        let b0, b1, b2, a0, a1, a2
        if (kind === "peaking") {
            b0 = 1 + al * A; b1 = -2 * c; b2 = 1 - al * A; a0 = 1 + al / A; a1 = -2 * c; a2 = 1 - al / A
        } else if (kind === "lowshelf") {
            b0 = A * ((A + 1) - (A - 1) * c + sA); b1 = 2 * A * ((A - 1) - (A + 1) * c); b2 = A * ((A + 1) - (A - 1) * c - sA)
            a0 = (A + 1) + (A - 1) * c + sA; a1 = -2 * ((A - 1) + (A + 1) * c); a2 = (A + 1) + (A - 1) * c - sA
        } else {
            b0 = A * ((A + 1) + (A - 1) * c + sA); b1 = -2 * A * ((A - 1) + (A + 1) * c); b2 = A * ((A + 1) + (A - 1) * c - sA)
            a0 = (A + 1) - (A - 1) * c + sA; a1 = 2 * ((A - 1) - (A + 1) * c); a2 = (A + 1) - (A - 1) * c - sA
        }
        const w = 2 * Math.PI * f / fs, cw = Math.cos(w), c2 = Math.cos(2 * w), sw = Math.sin(w), s2 = Math.sin(2 * w)
        const nr = b0 + b1 * cw + b2 * c2, ni = -(b1 * sw + b2 * s2), dr = a0 + a1 * cw + a2 * c2, di = -(a1 * sw + a2 * s2)
        return 10 * Math.log10((nr * nr + ni * ni) / (dr * dr + di * di))
    }
    // the whole curve at one frequency (what the graph draws)
    function totalDb(f) {
        let t = 0
        for (let i = 0; i < 10; i++) if (gains[i] !== 0) t += biquadDb(kinds[i], freqs[i], gains[i], qv[i], f)
        return t
    }
    // loudest point of the curve: the input is lowered by this much so it can't clip
    readonly property real peakDb: { let m = 0; for (let k = 0; k < 48; k++) m = Math.max(m, totalDb(20 * Math.pow(1000, k / 47))); return m }
    readonly property real preDb: autoHeadroom ? -peakDb : 0

    // ---- editing ----
    function setGain(i, g) { const a = gains.slice(); a[i] = Math.round(Math.max(-12, Math.min(12, g)) * 10) / 10; gains = a; preset = "Custom"; changed() }
    function setQ(i, q) { const a = qv.slice(); a[i] = Math.round(Math.max(0.3, Math.min(4, q)) * 10) / 10; qv = a; preset = "Custom"; changed() }
    function usePreset(name) { if (!presets[name]) return; gains = presets[name].slice(); qv = [0.7, 1, 1, 1, 1, 1, 1, 1, 1, 0.7]; preset = name; changed() }
    function changed() { applyT.restart(); saveT.restart() }

    // ---- persistence ----
    readonly property string path: Quickshell.env("HOME") + "/.config/glory/eq.json"
    readonly property string confPath: Quickshell.env("HOME") + "/.cache/glory/eq.conf"
    property bool loaded: false
    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (Array.isArray(j.gains) && j.gains.length === 10) root.gains = j.gains
                if (Array.isArray(j.q) && j.q.length === 10) root.qv = j.q
                root.preset = j.preset ?? "Custom"; root.autoHeadroom = j.autoHeadroom !== false; root.targetName = j.target ?? ""
                // no auto-engage at start: EasyEffects is the system EQ now, and two engines in the path loop
            } catch (e) {}
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }
    Timer { id: saveT; interval: 500; onTriggered: file.setText(JSON.stringify({ enabled: root.enabled, gains: root.gains, q: root.qv, preset: root.preset, autoHeadroom: root.autoHeadroom, target: root.targetName })) }
    Timer { id: startupT; interval: 4000; onTriggered: root.engage() }
    FileView { id: conf; path: root.confPath; blockWrites: true; printErrors: false }

    // ---- the engine ----
    function confText() {
        let nodes = '    { type = builtin name = pre label = linear control = { "Mult" = ' + Math.pow(10, preDb / 20).toFixed(4) + ' "Add" = 0.0 } }\n', links = "", prev = "pre"
        for (let i = 0; i < 10; i++) {
            const n = "eq" + (i + 1)
            nodes += '    { type = builtin name = ' + n + ' label = bq_' + kinds[i] + ' control = { "Freq" = ' + freqs[i] + '.0 "Q" = ' + qv[i].toFixed(2) + ' "Gain" = ' + gains[i].toFixed(2) + ' } }\n'
            links += '    { output = "' + prev + ':Out" input = "' + n + ':In" }\n'
            prev = n
        }
        return 'context.properties = { log.level = 0 }\n'
             + 'context.spa-libs = { audio.convert.* = audioconvert/libspa-audioconvert support.* = support/libspa-support }\n'
             + 'context.modules = [\n'
             + '  { name = libpipewire-module-rt args = { } flags = [ ifexists nofail ] }\n'
             + '  { name = libpipewire-module-protocol-native }\n  { name = libpipewire-module-client-node }\n  { name = libpipewire-module-adapter }\n'
             + '  { name = libpipewire-module-filter-chain\n    args = {\n      node.description = "GLORY EQ"\n      media.name = "GLORY EQ"\n'
             + '      filter.graph = {\n        nodes = [\n' + nodes + '        ]\n        links = [\n' + links + '        ]\n      }\n'
             + '      audio.channels = 2\n      audio.position = [ FL FR ]\n'
             + '      capture.props = { node.name = "glory_eq" media.class = Audio/Sink }\n'
             + '      playback.props = { node.name = "glory_eq_out" node.passive = true }\n    }\n  }\n]\n'
    }

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio && n.name !== "glory_eq")
    readonly property var eqNode: Pipewire.nodes.values.find(n => n.name === "glory_eq") ?? null
    readonly property var outNode: Pipewire.nodes.values.find(n => n.name === "glory_eq_out") ?? null
    readonly property var physNode: sinks.find(n => n.name === targetName) ?? null
    readonly property bool active: enabled && eqNode !== null && outNode !== null
    PwObjectTracker { objects: [root.eqNode, root.outNode, root.physNode, Pipewire.defaultAudioSink].filter(x => x) }

    function engage() {
        if (enabled && proc.running) return
        if (!targetName || !sinks.find(n => n.name === targetName)) {
            const d = Pipewire.defaultAudioSink
            targetName = d && d.name !== "glory_eq" ? d.name : (sinks[0]?.name ?? "")
        }
        if (!targetName) return
        conf.setText(confText())
        enabled = true
        launchT.start()
        saveT.restart()
    }
    function disengage() {
        if (!enabled) return
        enabled = false
        if (physNode) Quickshell.execDetached(["wpctl", "set-default", String(physNode.id)])
        proc.running = false
        saveT.restart()
    }
    function toggle() { enabled ? disengage() : engage() }
    // the user picked another real output: the EQ follows it (the default stays on the EQ)
    function retarget(node) { if (!node) return; targetName = node.name; saveT.restart(); routeT.restart() }

    Timer { id: launchT; interval: 400; onTriggered: proc.running = true }
    Process {
        id: proc
        // pkill first, so a crashed shell never leaves a second copy behind (anchored: this shell's own command line also contains the path)
        command: ["sh", "-c", "pkill -f '^pipewire -c .*glory/eq.conf'; sleep 0.2; exec pipewire -c " + root.confPath]
        onRunningChanged: if (!running && root.enabled) { root.enabled = false; saveT.restart() }
    }
    // once the sink exists: send it to the real device, make it the default, push the live values
    onEqNodeChanged: if (eqNode) routeT.restart()
    onOutNodeChanged: if (outNode) routeT.restart()
    onPhysNodeChanged: if (physNode && enabled) routeT.restart()
    Timer {
        id: routeT; interval: 500
        onTriggered: {
            if (!root.enabled || !root.eqNode || !root.outNode || !root.physNode) return
            const serial = root.physNode.properties["object.serial"]
            if (serial === undefined) { routeT.restart(); return }
            Quickshell.execDetached(["pw-metadata", String(root.outNode.id), "target.object", String(serial), "Spa:Id"])
            if (Pipewire.defaultAudioSink !== root.eqNode) Quickshell.execDetached(["wpctl", "set-default", String(root.eqNode.id)])
            root.push()
        }
    }
    // live values
    function push() {
        if (!eqNode) return
        let p = '"pre:Mult" ' + Math.pow(10, preDb / 20).toFixed(4)
        for (let i = 0; i < 10; i++) p += ' "eq' + (i + 1) + ':Gain" ' + gains[i].toFixed(2) + ' "eq' + (i + 1) + ':Q" ' + qv[i].toFixed(2)
        Quickshell.execDetached(["pw-cli", "s", String(eqNode.id), "Props", "{ params = [ " + p + " ] }"])
    }
    Timer { id: applyT; interval: 40; onTriggered: if (root.active) root.push() }
    onAutoHeadroomChanged: changed()

    // ---- spectrum (post-EQ when engaged) ----
    Process {
        running: root.viewing
        command: [Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python", Quickshell.shellPath("scripts/spectrum.py"), String(root.bars), root.enabled ? root.targetName : ""]
        stdout: SplitParser {
            onRead: line => {
                if (line.length < root.bars * 2) return
                const a = new Array(root.bars)
                for (let i = 0; i < root.bars; i++) a[i] = parseInt(line.substr(i * 2, 2), 16) / 255
                root.spec = a
            }
        }
    }

    IpcHandler {
        target: "eq"
        function on(): void { root.engage() }
        function off(): void { root.disengage() }
        function toggle(): void { root.toggle() }
        function set(band: int, gain: real): void { if (band >= 0 && band < 10) root.setGain(band, gain) }
        function preset(name: string): string { if (!root.presets[name]) return "no such preset: " + Object.keys(root.presets).join(", "); root.usePreset(name); return "ok " + name }
        function state(): string { return JSON.stringify({ enabled: root.enabled, active: root.active, target: root.targetName, preset: root.preset, gains: root.gains, preDb: Math.round(root.preDb * 10) / 10, node: root.eqNode?.id ?? -1 }) }
    }
}
