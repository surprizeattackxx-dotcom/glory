pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQml
import Qt.labs.folderlistmodel

// Which wallpaper is on, the folder of choices, and the palette taken from an image.
// The live scene is always one of the choices; an image recolours the whole shell.
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/Pictures/wallpapers"
    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/glory-wallpaper"

    // { kind: "scene" } or { kind: "image", path: "/..." } — the last one applied (drives the palette)
    property var current: ({ kind: "scene", path: "" })
    // targets: [] = every output, otherwise the output names that change
    signal requested(var desc, color ember, string field, string line, var targets)

    // ---- per-monitor / spanning --------------------------------------------------
    // screens: { "DP-1": "/path.png" | "scene", ... }   span: { path, screens: [...] } | null
    property var screens: ({})
    property var span: null
    // per-workspace wallpapers: { "3": "/path.png" }; base = what each output shows on
    // workspaces without one (what the picker set with All / an output)
    property var wsWalls: ({})
    property var base: ({})
    readonly property var outputs: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")
    function canvasOf(names) {
        const ss = outputs.filter(s => names.indexOf(s.name) >= 0)
        if (!ss.length) return null
        const x0 = Math.min(...ss.map(s => s.x)), y0 = Math.min(...ss.map(s => s.y))
        const x1 = Math.max(...ss.map(s => s.x + s.width)), y1 = Math.max(...ss.map(s => s.y + s.height))
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }
    function descOf(v) { return !v || v === "scene" ? { kind: "scene", path: "" } : { kind: "image", path: v } }
    // what one output should show
    function descFor(name) {
        if (span && span.screens.indexOf(name) >= 0) {
            const c = canvasOf(span.screens)
            if (c) return { kind: "image", path: span.path, span: true, canvas: c }
        }
        return descOf(screens[name] ?? (current.kind === "image" ? current.path : "scene"))
    }
    // the "target" the picker offers: all | <output name> | span2 | span3
    readonly property var targets: [{ id: "all", name: "All" }, { id: "ws", name: "This workspace" }].concat(outputs.map(s => ({ id: s.name, name: s.name === "HDMI-A-1" ? "TV" : s.name })))
        .concat([{ id: "span2", name: "Span DP-1 + DP-2" }, { id: "span3", name: "Span all 3" }])
    property string target: "all"
    function spanScreens(t) { return t === "span3" ? outputs.map(s => s.name) : ["DP-1", "DP-2"] }
    function save() { store.setText(JSON.stringify({ screens: screens, span: span, base: base, wsWalls: wsWalls, last: current.kind === "image" ? current.path : "scene" })) }

    // ---- live preview from the picker: a quick crossfade on the targeted outputs ----
    property string previewPath: ""
    property var previewOn: []           // output names
    function preview(path, names) { previewPath = path || ""; previewOn = path ? names : [] }
    function previewFor(name) { return previewOn.indexOf(name) >= 0 ? previewPath : "" }

    // ---- wallpaper per workspace ----------------------------------------------------
    readonly property int focusedWs: Hyprland.focusedWorkspace?.id ?? -1
    function wsHas(id) { return wsWalls[String(id)] !== undefined }
    function forgetWs(id) {
        const k = String(id ?? focusedWs)
        if (!wsHas(k)) return
        const m = Object.assign({}, wsWalls); delete m[k]; wsWalls = m
        save()
        syncWorkspaces()
    }
    // a monitor's active workspace changed (or a map entry did): show what belongs there
    function wsShow(mon, wsId) {
        if (!mon || mon === "WAYLAND-1" || (span && span.screens.indexOf(mon) >= 0)) return
        const want = wsWalls[String(wsId)] ?? base[mon]
        if (!want || want === screens[mon]) return
        apply(descOf(want).kind === "scene" ? { kind: "scene" } : { kind: "image", path: want }, mon, true)
    }
    function syncWorkspaces() {
        for (const m of Hyprland.monitors.values) if (m.activeWorkspace) wsShow(m.name, m.activeWorkspace.id)
    }
    Instantiator {
        model: Hyprland.monitors
        delegate: QtObject {
            required property var modelData
            readonly property int ws: modelData.activeWorkspace?.id ?? -1
            // quick flicks through workspaces only switch once you land
            property Timer settle: Timer { interval: 140; onTriggered: root.wsShow(modelData.name, ws) }
            onWsChanged: if (ws >= 0 && root.ready) settle.restart()
        }
    }
    property bool ready: false

    // ---- start every monitor's transition at the same moment ----
    // Each output loads the new image on its own, so without this the first one
    // to finish decoding would switch seconds before the others.
    signal go(int gen)
    property int syncGen: 0
    property var syncWait: ({})
    property bool syncArmed: false
    function announce(d, ember, field, line, targets) {
        syncGen++
        syncWait = {}
        syncArmed = false
        requested(d, ember, field, line, targets ?? [])   // every targeted Wallpaper joins synchronously here
        syncArmed = true
        goLimit.restart()
        syncCheck()
    }
    function syncJoin(key) { syncWait[key] = false }
    function syncReady(key, gen) { if (gen !== syncGen) return; syncWait[key] = true; syncCheck() }
    function syncCheck() {
        if (!syncArmed) return
        const v = Object.keys(syncWait).map(k => syncWait[k])
        if (v.length && v.every(x => x)) { goLimit.stop(); syncArmed = false; go(syncGen) }
    }
    // don't let one slow output hold the rest forever
    Timer { id: goLimit; interval: 10000; onTriggered: if (root.syncArmed) { root.syncArmed = false; root.go(root.syncGen) } }

    // ---- choices ------------------------------------------------------------
    FolderListModel {
        id: folder
        folder: "file://" + root.dir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
        showDirs: false
        sortField: FolderListModel.Name
    }
    readonly property var files: {
        const out = []
        for (let i = 0; i < folder.count; i++) out.push({ name: folder.get(i, "fileBaseName"), path: folder.get(i, "filePath") })
        return out
    }
    readonly property var choices: [{ kind: "scene", name: "Living Viewport", path: "" }].concat(files.map(f => ({ kind: "image", name: f.name, path: f.path })))

    // ---- persistence ----------------------------------------------------------
    FileView {
        id: store
        path: root.stateFile
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        const t = (store.text() ?? "").trim()
        let last = t
        if (t.startsWith("{")) {
            try { const j = JSON.parse(t); screens = j.screens ?? {}; span = j.span ?? null; last = j.last ?? "scene"
                  wsWalls = j.wsWalls ?? {}; base = j.base ?? Object.assign({}, screens) } catch (e) {}
        }
        if (last.startsWith("/")) { current = { kind: "image", path: last }; palettise(last, false, []) }
        else Scene.override = null
        Qt.callLater(() => { root.ready = true; root.syncWorkspaces() })
    }

    // ---- palette from an image ---------------------------------------------------
    property var pending: null
    property bool first: false
    property bool paletteReady: false
    property bool mapsReady: false
    property string fieldPath: ""
    property string linePath: ""
    property var pendingPalette: null

    function finishPending() {
        if (!pending || !paletteReady || !mapsReady) return
        const d = pending, pal = pendingPalette, initial = first
        pending = null; pendingPalette = null; first = false
        current = { kind: d.kind, path: d.path }
        if (!initial) announce(d, pal.ember, fieldPath, linePath, pendingTargets)
        fieldPath = ""; linePath = ""
    }
    function parseMaps(text) {
        const parts = text.trim().split(/\s+/)
        // Not cut out yet: cut it out now (~5-7 s on the CPU) and wait for it.
        if (parts[0] === "pending" && pending) {
            compute.forPath = pending.path
            compute.running = false
            compute.command = [outlinePy, Quickshell.shellPath("scripts/poke-outline.py"), pending.path]
            compute.running = true
            computeLimit.restart()
            computeNote.restart()
            return
        }
        useMaps(parts)
    }
    function useMaps(parts) {
        fieldPath = parts.length >= 2 && parts[0] !== "no-outline" && parts[0] !== "pending" ? parts[0] : ""
        linePath = fieldPath ? parts[1] : ""
        mapsReady = true
        finishPending()
    }
    Process {
        id: compute
        property string forPath: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.pending || root.mapsReady || root.pending.path !== compute.forPath) return
                computeLimit.stop()
                root.useMaps(text.trim().split(/\s+/))
            }
        }
    }
    // Past this the wallpaper changes anyway with the plain transition; the
    // cut-out keeps going and is cached for next time.
    Timer {
        id: computeLimit; interval: Math.max(1, Config.s.outlineWait) * 1000
        onTriggered: if (root.pending && !root.mapsReady) root.useMaps(["pending"])
    }
    // Say why nothing is happening yet if the cut-out is slow.
    Timer {
        id: computeNote; interval: 1500
        onTriggered: if (root.pending && !root.mapsReady && !root.first)
            Quickshell.execDetached(["notify-send", "-a", "Wallpaper", "-t", "5000", "Preparing wallpaper", "Cutting out the character for the outline..."])
    }
    // The picker calls this for the highlighted card, so it's usually ready
    // before Enter is pressed. One pre-cut at a time: a newer card replaces it.
    Process { id: precut }
    function prepare(path) {
        if (!Config.s.outline) return
        if (!path || (precut.running && precut.command[2] === path)) return
        precut.running = false
        precut.command = [outlinePy, Quickshell.shellPath("scripts/poke-outline.py"), path]
        precut.running = true
    }
    readonly property string outlinePy: Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python"
    // Cut out the whole folder at low priority on the CPU (skips cached files,
    // only one warm-up runs at a time). Re-run every 30 min to catch new wallpapers.
    Timer {
        interval: 20000; running: true
        onTriggered: { root.warmFolder(); interval = 1800000; repeat = true; restart() }
    }
    function warmFolder() {
        if (!Config.s.outlineWarm || !Config.s.outline || Desk.gameMode) return
        Quickshell.execDetached([root.outlinePy, Quickshell.shellPath("scripts/poke-outline.py"), "--warm", root.dir])
    }
    Process {
        id: outline
        stdout: StdioCollector { onStreamFinished: root.parseMaps(text) }
    }
    ColorQuantizer { id: quant; depth: 3; rescaleSize: 96 }
    Connections {
        target: quant
        function onColorsChanged() {
            if (!root.pending || quant.colors.length === 0) return
            const d = root.pending
            const pal = root.derive(quant.colors)
            Scene.override = pal
            root.pendingPalette = pal
            root.paletteReady = true
            root.finishPending()
        }
    }
    property var pendingTargets: []
    function palettise(path, announce, targets, desc, noOutline) {
        pending = desc ?? { kind: "image", path: path }
        pendingTargets = targets ?? []
        first = !announce
        paletteReady = false; mapsReady = false
        pendingPalette = null; fieldPath = ""; linePath = ""
        outline.running = false
        // spanning images don't line up with the per-output cut-out maps: plain transition
        if (!Config.s.outline || noOutline) { Qt.callLater(() => root.useMaps(["no-outline"])) }
        else {
            outline.command = [outlinePy, Quickshell.shellPath("scripts/poke-outline.py"), path, "--cached"]
            outline.running = true
        }
        quant.source = ""
        quant.source = "file://" + path
    }

    function vivid(c) { return c.hslSaturation * (1 - Math.abs(2 * c.hslLightness - 1)) }
    function hueDist(a, b) { const d = Math.abs(a.hslHue - b.hslHue); return Math.min(d, 1 - d) }
    function derive(colors) {
        const cs = colors.slice().sort((x, y) => vivid(y) - vivid(x))
        const darkest = colors.reduce((a, b) => b.hslLightness < a.hslLightness ? b : a)
        const B = cs[0]
        const C = cs.find(c => hueDist(c, B) > 0.07) ?? cs[1] ?? B
        const hue = B.hslHue < 0 ? 0 : B.hslHue
        const A = Qt.hsla(darkest.hslHue < 0 ? hue : darkest.hslHue, Math.min(0.5, darkest.hslSaturation), Math.min(0.09, darkest.hslLightness * 0.6), 1)
        const D = Qt.hsla(hue, Math.max(0.5, B.hslSaturation), 0.72, 1)
        const ember = Qt.hsla(hue, Math.max(0.6, B.hslSaturation), 0.66, 1)
        return {
            a: A,
            b: Qt.hsla(B.hslHue < 0 ? 0 : B.hslHue, Math.max(0.4, B.hslSaturation) * 0.9, Math.max(0.3, Math.min(0.5, B.hslLightness)), 1),
            c: Qt.hsla(C.hslHue < 0 ? hue : C.hslHue, Math.max(0.35, C.hslSaturation) * 0.9, Math.max(0.28, Math.min(0.46, C.hslLightness)), 1),
            d: D, ember: ember
        }
    }

    // ---- actions ------------------------------------------------------------------
    // apply a choice to Wall.target (all / one output / span)
    function apply(choice, tgt, fromWs) {
        if (!choice) return
        const t = tgt ?? target
        const val = choice.kind === "scene" ? "scene" : choice.path
        if (t === "ws") {
            // this workspace keeps its own wallpaper; show it now on the monitor it lives on
            const ws = Hyprland.focusedWorkspace
            if (!ws) return
            const m = Object.assign({}, wsWalls); m[String(ws.id)] = val; wsWalls = m
            const mon = ws.monitor?.name ?? Hyprland.focusedMonitor?.name
            if (screens[mon] === val) { save(); return }
            apply(choice, mon, true)
            return
        }
        let names = [], desc
        if (t === "span2" || t === "span3") {
            if (choice.kind === "scene") return             // the live scene already flows across outputs
            const sc = spanScreens(t)
            span = { path: choice.path, screens: sc }
            const ns = Object.assign({}, screens); for (const n of sc) delete ns[n]; screens = ns
            names = sc
            desc = { kind: "image", path: choice.path, span: true, canvas: canvasOf(sc) }
        } else if (t === "all") {
            if (!span && outputs.every(o => (screens[o.name] ?? (current.kind === "image" ? current.path : "scene")) === val)) {
                if (!fromWs) { const b = {}; for (const o of outputs) b[o.name] = val; base = b; save() }
                return
            }
            span = null
            const ns = {}; for (const o of outputs) ns[o.name] = val; screens = ns
            if (!fromWs) { const b = {}; for (const o of outputs) b[o.name] = val; base = b }
            names = []
            desc = descOf(val)
        } else {
            if (span && span.screens.indexOf(t) >= 0) {
                // leaving a span: the other spanned outputs keep showing their part
                const rest = span.screens.filter(n => n !== t)
                const ns = Object.assign({}, screens)
                for (const n of rest) ns[n] = span.path
                screens = ns; span = null
            }
            if (!fromWs) { const b = Object.assign({}, base); b[t] = val; base = b }
            if (screens[t] === val) { save(); return }
            const ns = Object.assign({}, screens); ns[t] = val; screens = ns
            names = [t]
            desc = descOf(val)
        }
        current = { kind: desc.kind, path: desc.path ?? "" }
        save()
        if (desc.kind === "scene") {
            Scene.override = null
            announce(desc, Scene.colD, "", "", names)
        } else palettise(desc.path, true, names, desc, !!desc.span)
    }
    function applyPath(path, tgt) { apply(path === "scene" ? { kind: "scene" } : { kind: "image", path: path }, tgt) }
}
