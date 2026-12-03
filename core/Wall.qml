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

    // { kind: "scene", scene: "space"|"aurora"|"horizon" } or { kind: "image", path: "/..." } — drives the palette
    property var current: ({ kind: "scene", scene: "space", path: "" })
    // targets: [] = every output, otherwise the output names that change
    signal requested(var desc, color ember, string field, string line, var targets)

    // ---- what each screen should show: ONE source of truth ---------------------------
    //   span     { path, screens: [...] } | null      an image stretched across outputs
    //   wsWalls  { "<ws id>": "/path" | "scene" }      a workspace's own wallpaper
    //   base     { "<output>": "/path" | "scene" }     an output's normal wallpaper
    // desired(output) = span > that output's active workspace > base. Every change to these
    // goes through reconcile(), which compares desired with what's shown (`screens`) and runs
    // ONE synced transition per group of outputs that need the same thing.
    property var span: null
    property var wsWalls: ({})
    property var base: ({})
    property var screens: ({})            // what each output shows now: "/path" | "scene" | "span:/path"
    readonly property var outputs: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")
    onOutputsChanged: if (ready) settle.restart()
    function canvasOf(names) {
        const ss = outputs.filter(s => names.indexOf(s.name) >= 0)
        if (!ss.length) return null
        const x0 = Math.min(...ss.map(s => s.x)), y0 = Math.min(...ss.map(s => s.y))
        const x1 = Math.max(...ss.map(s => s.x + s.width)), y1 = Math.max(...ss.map(s => s.y + s.height))
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }
    function descOf(v) {
        if (!v || v === "scene" || v.startsWith("scene:"))
            return { kind: "scene", scene: v && v.startsWith("scene:") ? v.slice(6) : "space", path: "" }
        return { kind: "image", path: v }
    }
    function activeWs(name) { return Hyprland.monitors.values.find(m => m.name === name)?.activeWorkspace?.id ?? -1 }
    // the value key an output should show
    function desiredKey(name) {
        if (span && span.screens.indexOf(name) >= 0) return "span:" + span.path
        const w = wsWalls[String(activeWs(name))]
        if (w !== undefined) return w
        return base[name] ?? (current.kind === "image" ? current.path : ("scene:" + (current.scene ?? "space")))
    }
    function descOfKey(k) {
        if (k.startsWith("span:")) return { kind: "image", path: k.slice(5), span: true, canvas: canvasOf(span?.screens ?? []) }
        return descOf(k)
    }
    // what one output should show (used by the viewports, picker, depth effects)
    function descFor(name) { return descOfKey(desiredKey(name)) }

    // the "target" offered by IPC / Wallhaven: all | ws | <output> | span2 | span3 (or an array of outputs)
    readonly property var workOutputs: outputs.filter(s => !Desk.isViewport(s.name))
    readonly property var targets: [{ id: "all", name: "All" }, { id: "ws", name: "This workspace" }].concat(outputs.map(s => ({ id: s.name, name: Desk.displayName(s.name) })))
        .concat([{ id: "span2", name: workOutputs.length >= 2 ? "Span " + workOutputs.map(s => s.name).join(" + ") : "Span work" }, { id: "span3", name: "Span all " + outputs.length }])
    property string target: "all"
    function spanScreens(t) { return t === "span3" ? outputs.map(s => s.name) : workOutputs.map(s => s.name) }
    function save() { store.setText(JSON.stringify({ base: base, span: span, wsWalls: wsWalls, screens: screens, last: current.kind === "image" ? current.path : ("scene:" + (current.scene ?? "space")) })) }

    // ---- live preview from the picker: a quick crossfade on the targeted outputs ----
    property string previewPath: ""
    property var previewOn: []           // output names
    function preview(path, names) { previewPath = path || ""; previewOn = path ? names : [] }
    function previewFor(name) { return previewOn.indexOf(name) >= 0 ? previewPath : "" }

    // ---- wallpaper per workspace ----------------------------------------------------
    readonly property int focusedWs: Hyprland.focusedWorkspace?.id ?? -1
    function wsHas(id) { return wsWalls[String(id)] !== undefined }
    function setWs(id, val) { const m = Object.assign({}, wsWalls); m[String(id)] = val; wsWalls = m; save(); reconcile() }
    function forgetWs(id) {
        const k = String(id ?? focusedWs)
        if (!wsHas(k)) return
        const m = Object.assign({}, wsWalls); delete m[k]; wsWalls = m
        save(); reconcile()
    }
    // a monitor switched workspace: settle (quick flicks only switch once you land), then reconcile
    Instantiator {
        model: Hyprland.monitors
        delegate: QtObject {
            required property var modelData
            readonly property int ws: modelData.activeWorkspace?.id ?? -1
            onWsChanged: if (ws >= 0 && root.ready) settle.restart()
        }
    }
    Timer { id: settle; interval: 140; onTriggered: root.reconcile() }
    property bool ready: false

    // ---- reconcile: shown -> desired, grouped, queued ------------------------------
    property var queue: []               // [{ key, names }]
    property bool busy: false            // a transition is being prepared (palette / cut-out)
    // never let a stuck preparation block the queue
    Timer { id: busyLimit; interval: Math.max(12, Config.s.outlineWait + 6) * 1000; onTriggered: if (root.busy) { root.busy = false; root.next() } }
    function reconcile() {
        const groups = {}
        for (const o of outputs) {
            const want = desiredKey(o.name)
            if (screens[o.name] === want) continue
            ;(groups[want] = groups[want] ?? []).push(o.name)
        }
        const keys = Object.keys(groups)
        if (!keys.length) return
        const sc = Object.assign({}, screens)
        const q = queue.filter(j => !keys.some(k => j.names.some(n => groups[k].indexOf(n) >= 0)))   // superseded jobs go
        for (const k of keys) { for (const n of groups[k]) sc[n] = k; q.push({ key: k, names: groups[k] }) }
        screens = sc
        queue = q
        save()
        next()
    }
    function next() {
        // one change at a time: wait until the previous one has actually started on every output
        if (busy || syncArmed || !queue.length) return
        const j = queue[0]; queue = queue.slice(1)
        const d = descOfKey(j.key)
        current = { kind: d.kind, scene: d.scene ?? "space", path: d.path ?? "" }
        if (d.kind === "scene") {
            Scene.override = null
            announce(d, Scene.colD, "", "", j.names)
            Qt.callLater(next)
        } else {
            busy = true
            busyLimit.restart()
            palettise(d.path, true, j.names, d, !!d.span)
        }
    }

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
        if (v.length && v.every(x => x)) { goLimit.stop(); syncArmed = false; go(syncGen); Qt.callLater(next) }
    }
    // don't let one slow output hold the rest forever
    Timer { id: goLimit; interval: 10000; onTriggered: if (root.syncArmed) { root.syncArmed = false; root.go(root.syncGen); Qt.callLater(root.next) } }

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
    readonly property var sceneChoices: [
        { kind: "scene", scene: "space",   name: "Living Viewport", path: "scene:space" },
        { kind: "scene", scene: "aurora",  name: "Aurora Sky",      path: "scene:aurora" },
        { kind: "scene", scene: "horizon", name: "Synth Horizon",   path: "scene:horizon" },
        { kind: "scene", scene: "cyber",   name: "Cyber Rain",      path: "scene:cyber" },
        { kind: "scene", scene: "orbital", name: "Orbital Rings",   path: "scene:orbital" }
    ]
    readonly property var choices: sceneChoices.concat(files.map(f => ({ kind: "image", name: f.name, path: f.path })))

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
            try { const j = JSON.parse(t); span = j.span ?? null; last = j.last ?? "scene"
                  wsWalls = j.wsWalls ?? {}; base = j.base ?? j.screens ?? {} } catch (e) {}
        }
        if (last.startsWith("/")) { current = { kind: "image", path: last }; palettise(last, false, []) }
        else Scene.override = null
        // the viewports start on what's desired, so nothing transitions at start-up
        const sc = {}; for (const o of outputs) sc[o.name] = desiredKey(o.name); screens = sc
        Qt.callLater(() => { root.ready = true; root.reconcile() })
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
        if (!initial) { busy = false; Qt.callLater(next) }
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
    // tgt: "all" | "ws" | "span2" | "span3" | "<output>" | ["<output>", ...]   (default: Wall.target)
    function apply(choice, tgt) {
        if (!choice) return
        const t = tgt ?? target
        const val = choice.kind === "scene" ? ("scene:" + (choice.scene ?? "space")) : choice.path
        if (t === "ws") { setWs(focusedWs, val); return }
        if (t === "span2" || t === "span3") {
            if (choice.kind === "scene") return             // the live scene already flows across outputs
            span = { path: choice.path, screens: spanScreens(t) }
        } else {
            const names = t === "all" ? outputs.map(o => o.name) : (Array.isArray(t) ? t : [t])
            const b = Object.assign({}, base)
            if (span && names.some(n => span.screens.indexOf(n) >= 0)) {
                // leaving a span: the other spanned outputs keep showing that image on their own
                for (const n of span.screens) if (names.indexOf(n) < 0) b[n] = span.path
                span = null
            }
            for (const n of names) b[n] = val
            base = b
        }
        save()
        reconcile()
    }
    function applyPath(path, tgt) {
        const isScene = path === "scene" || path.startsWith("scene:")
        apply(isScene ? { kind: "scene", scene: path.startsWith("scene:") ? path.slice(6) : "space" } : { kind: "image", path: path }, tgt)
    }
}
