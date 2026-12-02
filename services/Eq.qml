pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.core

// The audio tuner's data: GLORY is a front-end for EasyEffects (the Flatpak), which does the processing.
//   - presets, the loaded one, global bypass: EasyEffects' own command line (`easyeffects -p / -s / -b / -l`)
//   - the curve: read straight from the loaded preset's JSON (its equalizer bands), drawn by the panel
//   - the spectrum: scripts/spectrum.py on the output device (so it shows the sound after the effects)
// Nothing here touches PipeWire routing; EasyEffects owns that.
Singleton {
    id: root
    readonly property string app: "com.github.wwmm.easyeffects"
    readonly property string dir: Quickshell.env("HOME") + "/.var/app/" + app + "/data/easyeffects/output"

    property var presets: []                    // names
    property string current: ""                 // the loaded output preset
    property bool bypassed: false
    property bool viewing: false                // the tuner panel is open: poll + spectrum
    property var spec: new Array(56).fill(0)
    readonly property int bars: 56
    readonly property bool running: Pipewire.nodes.values.some(n => n.name === "easyeffects_sink")
    readonly property bool enabled: running && !bypassed          // effects are shaping the sound

    // ---- what the loaded preset does ----
    property var bands: []                      // [{ type, f, g, q }] sorted by frequency
    property var chain: []                      // ["EQUALIZER", "CONVOLVER", ...]
    property real inGain: 0
    property real outGain: 0
    property string error: ""

    // ---- the maths (RBJ biquads) ----
    function biquadDb(type, f0, g, q, f) {
        const fs = 48000, A = Math.pow(10, g / 40), w0 = 2 * Math.PI * f0 / fs
        const c = Math.cos(w0), s = Math.sin(w0), al = s / (2 * Math.max(0.1, q)), sA = 2 * Math.sqrt(A) * al
        let b0, b1, b2, a0, a1, a2
        switch (type) {
        case "Bell": b0 = 1 + al * A; b1 = -2 * c; b2 = 1 - al * A; a0 = 1 + al / A; a1 = -2 * c; a2 = 1 - al / A; break
        case "Lo-shelf":
            b0 = A * ((A + 1) - (A - 1) * c + sA); b1 = 2 * A * ((A - 1) - (A + 1) * c); b2 = A * ((A + 1) - (A - 1) * c - sA)
            a0 = (A + 1) + (A - 1) * c + sA; a1 = -2 * ((A - 1) + (A + 1) * c); a2 = (A + 1) + (A - 1) * c - sA; break
        case "Hi-shelf":
            b0 = A * ((A + 1) + (A - 1) * c + sA); b1 = -2 * A * ((A - 1) + (A + 1) * c); b2 = A * ((A + 1) + (A - 1) * c - sA)
            a0 = (A + 1) - (A - 1) * c + sA; a1 = 2 * ((A - 1) - (A + 1) * c); a2 = (A + 1) - (A - 1) * c - sA; break
        case "Hi-pass": b0 = (1 + c) / 2; b1 = -(1 + c); b2 = (1 + c) / 2; a0 = 1 + al; a1 = -2 * c; a2 = 1 - al; break
        case "Lo-pass": b0 = (1 - c) / 2; b1 = 1 - c; b2 = (1 - c) / 2; a0 = 1 + al; a1 = -2 * c; a2 = 1 - al; break
        case "Notch": b0 = 1; b1 = -2 * c; b2 = 1; a0 = 1 + al; a1 = -2 * c; a2 = 1 - al; break
        default: return 0
        }
        const w = 2 * Math.PI * f / fs, cw = Math.cos(w), c2 = Math.cos(2 * w), sw = Math.sin(w), s2 = Math.sin(2 * w)
        const nr = b0 + b1 * cw + b2 * c2, ni = -(b1 * sw + b2 * s2), dr = a0 + a1 * cw + a2 * c2, di = -(a1 * sw + a2 * s2)
        return 10 * Math.log10(Math.max(1e-12, (nr * nr + ni * ni) / (dr * dr + di * di)))
    }
    function totalDb(f) { let t = 0; for (const b of bands) t += biquadDb(b.type, b.f, b.g, b.q, f); return t }

    // ---- live editing: copy the loaded preset to "GLORY Live", change band gains, reload it ----
    property int loadTick: 0                    // bumps when a preset is loaded (not on own edits)
    property real lastEdit: 0
    readonly property string liveName: "GLORY Live"
    function setBandGain(i, g) {
        if (i < 0 || i >= bands.length) return
        lastEdit = Date.now()
        const b = bands.slice(); b[i] = Object.assign({}, b[i], { g: Math.max(-12, Math.min(12, g)) }); bands = b
    }
    function applyLive() {
        lastEdit = Date.now()
        const gains = {}; for (const b of bands) gains[b.key] = b.g
        const src = dir + "/" + current + ".json", dst = dir + "/" + liveName + ".json"
        const py = "import sys,json\nd=json.load(open(sys.argv[1]));g=json.loads(sys.argv[3])\n" +
            "o=d['output'];k=next(x for x in o if x.startswith('equalizer'))\n" +
            "for s in ('left','right'):\n  for n,v in g.items():\n    if s in o[k] and n in o[k][s]: o[k][s][n]['gain']=v\n" +
            "json.dump(d,open(sys.argv[2],'w'),indent=4)"
        writeP.command = ["python3", "-c", py, src, dst, JSON.stringify(gains)]
        writeP.running = true
    }
    Process { id: writeP; onExited: { root.current = root.liveName; root.load(root.liveName); if (!root.presets.includes(root.liveName)) root.loadPresets() } }

    // ---- EasyEffects command line ----
    function ee(args) { return ["flatpak", "run", app].concat(args) }
    function refresh() { if (!stateP.running) stateP.running = true }
    function loadPresets() { if (!listP.running) listP.running = true }
    // ---- auto: the preset follows the app that is playing ----
    // Pick a preset while an app is playing and GLORY remembers it for that app; when that app is the one playing
    // again, its preset loads by itself. Rules live in ~/.local/state/glory-eq-rules.json  { "spotify": "Bass Boosted" }
    readonly property bool auto: Config.s.eqAuto
    property string playing: ""                     // key of the app currently making sound (binary name, lowercase)
    property string playingName: ""                 // for display
    property var rules: ({})
    property string candidate: ""
    property bool appReady: false
    readonly property var ignore: ["speech-dispatcher", "sd_dummy", "easyeffects", "glory", "pw-", "pipewire", "spectrum", "peak detect"]
    function pick(name) {
        load(name)
        if (auto && playing && name !== liveName) { const r = Object.assign({}, rules); r[playing] = name; rules = r; saveRules() }
    }
    function forgetApp() { if (!playing) return; const r = Object.assign({}, rules); delete r[playing]; rules = r; saveRules() }
    function saveRules() { ruleFile.setText(JSON.stringify(rules, null, 1)) }
    FileView {
        id: ruleFile
        path: Quickshell.env("HOME") + "/.local/state/glory-eq-rules.json"
        printErrors: false
        onLoaded: { try { root.rules = JSON.parse(text()) } catch (e) {} }
    }
    Process {
        id: appP
        command: ["pactl", "-f", "json", "list", "sink-inputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                let best = null
                try {
                    for (const s of JSON.parse(text)) {
                        if (s.corked) continue
                        const p = s.properties ?? {}
                        const bin = (p["application.process.binary"] ?? "").toLowerCase(), nm = p["application.name"] ?? ""
                        const id = bin || nm.toLowerCase()
                        if (!id || root.ignore.some(x => id.includes(x) || nm.toLowerCase().includes(x))) continue
                        if (!best || s.index > best.index) best = { index: s.index, id: id, name: nm || id }
                    }
                } catch (e) { return }
                if (!best) return                                     // silence: keep whatever is loaded
                if (best.id === root.playing) { root.candidate = ""; return }
                if (root.candidate !== best.id) { root.candidate = best.id; return }      // must hold for two polls
                root.candidate = ""
                root.playing = best.id; root.playingName = best.name
                const want = root.rules[best.id]
                if (root.auto && want && want !== root.current && root.presets.indexOf(want) >= 0) {
                    root.load(want)
                    if (root.playingReady && !Desk.gameMode) Island.splash("\uf1de", "EQ · " + want, "for " + best.name, "ok", -1, 2600)
                }
            }
        }
    }
    Timer { interval: 2000; repeat: true; running: root.auto && root.running; onTriggered: if (!appP.running) appP.running = true }
    Timer { running: true; interval: 6000; onTriggered: root.playingReady = true }

    function load(name) { if (name !== liveName) lastEdit = 0; current = name; loadP.command = ee(["-l", name]); loadP.running = true }
    function setBypass(on) { bypassed = on; byP.command = ee(["-b", on ? "1" : "2"]); byP.running = true }
    function toggleBypass() { setBypass(!bypassed) }
    function openApp() { Quickshell.execDetached(ee([])) }

    Process { id: loadP; onExited: root.refresh() }
    Process { id: byP; onExited: root.refresh() }
    Process {
        id: listP
        command: root.ee(["-p"])
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []; let inOutput = false
                for (const l of text.split("\n")) {
                    if (/^Output presets/i.test(l)) inOutput = true
                    else if (/^Input presets|^No output/i.test(l)) inOutput = false
                    else if (inOutput) { const m = l.match(/^\d+\t(.+)$/); if (m) out.push(m[1].trim()) }
                }
                root.presets = out
            }
        }
    }
    // the loaded output preset and the bypass flag in one go
    Process {
        id: stateP
        command: ["sh", "-c", root.ee(["-s"]).join(" ") + "; echo '@@'; " + root.ee(["-b", "3"]).join(" ")]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/output:\s*(.*)/)
                if (m && m[1].trim()) root.current = m[1].trim()
                const b = text.split("@@")[1]?.trim()
                if (b === "1") root.bypassed = true; else if (b === "2") root.bypassed = false
            }
        }
    }
    Timer { interval: 4000; repeat: true; running: root.viewing; onTriggered: root.refresh() }
    onViewingChanged: if (viewing) { refresh(); loadPresets() }

    // ---- the preset file ----
    FileView {
        id: preset
        path: root.current ? root.dir + "/" + root.current + ".json" : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.parse(text())
        onLoadFailed: { root.bands = []; root.chain = []; root.error = "no preset file" }
    }
    function parse(t) {
        try {
            const o = JSON.parse(t).output ?? {}
            const eqKey = Object.keys(o).find(k => k.startsWith("equalizer"))
            const eq = eqKey ? o[eqKey] : null
            const out = []
            if (eq && eq.left) for (const k of Object.keys(eq.left)) {
                const b = eq.left[k]
                if (!b || b.type === "Off" || b.mute) continue
                out.push({ key: k, type: b.type, f: b.frequency, g: b.gain ?? 0, q: b.q ?? 1 })
            }
            out.sort((a, b) => a.f - b.f)
            bands = out
            if (Date.now() - lastEdit > 3000) loadTick++
            inGain = eq?.["input-gain"] ?? 0
            outGain = eq?.["output-gain"] ?? 0
            chain = (o.plugins_order ?? []).map(n => n.replace(/#\d+$/, "").replace(/_/g, " ").toUpperCase())
            error = ""
        } catch (e) { bands = []; chain = []; error = "couldn't read the preset" }
    }

    // ---- spectrum of what's playing, after the effects ----
    readonly property string outSink: {
        const d = Pipewire.defaultAudioSink
        if (d && d.name !== "easyeffects_sink") return d.name
        return Pipewire.nodes.values.find(n => n.isSink && !n.isStream && n.audio && n.name !== "easyeffects_sink")?.name ?? ""
    }
    Process {
        running: root.viewing
        command: [Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python", Quickshell.shellPath("scripts/spectrum.py"), String(root.bars), root.outSink]
        stdout: SplitParser {
            onRead: line => {
                if (line.length < root.bars * 2) return
                const a = new Array(root.bars)
                for (let i = 0; i < root.bars; i++) a[i] = parseInt(line.substr(i * 2, 2), 16) / 255
                root.spec = a
            }
        }
    }

    Component.onCompleted: { refresh(); loadPresets() }

    IpcHandler {
        target: "eq"
        function load(name: string): string { if (root.presets.indexOf(name) < 0) return "no such preset: " + root.presets.join(", "); root.pick(name); return "ok " + name }
        function rules(): string { return JSON.stringify({ auto: root.auto, app: root.playing, rules: root.rules }) }
        function forget(): void { root.forgetApp() }
        function bypass(on: bool): void { root.setBypass(on) }
        function toggle(): void { root.toggleBypass() }
        function open(): void { root.openApp() }
        function band(i: int, g: real): string { root.setBandGain(i, g); root.applyLive(); return 'ok' }
        function state(): string { return JSON.stringify({ running: root.running, bypassed: root.bypassed, current: root.current, presets: root.presets, bands: root.bands.length, chain: root.chain, inGain: root.inGain }) }
    }
}
