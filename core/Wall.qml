pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Qt.labs.folderlistmodel

// Which wallpaper is on, the folder of choices, and the palette taken from an image.
// The live scene is always one of the choices; an image recolours the whole shell.
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/Pictures/wallpapers"
    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/glory-wallpaper"

    // { kind: "scene" } or { kind: "image", path: "/..." }
    property var current: ({ kind: "scene", path: "" })
    signal requested(var desc, color ember, string field, string line)

    // ---- start every monitor's transition at the same moment ----
    // Each output loads the new image on its own, so without this the first one
    // to finish decoding would switch seconds before the others.
    signal go(int gen)
    property int syncGen: 0
    property var syncWait: ({})
    property bool syncArmed: false
    function announce(d, ember, field, line) {
        syncGen++
        syncWait = {}
        syncArmed = false
        requested(d, ember, field, line)        // every Wallpaper joins synchronously here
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
        const p = (store.text() ?? "").trim()
        if (p.startsWith("/")) { current = { kind: "image", path: p }; palettise(p, false) }
        else Scene.override = null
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
        current = d
        if (!initial) announce(d, pal.ember, fieldPath, linePath)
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
        if (!Config.s.outlineWarm || !Config.s.outline) return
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
    function palettise(path, announce) {
        pending = { kind: "image", path: path }
        first = !announce
        paletteReady = false; mapsReady = false
        pendingPalette = null; fieldPath = ""; linePath = ""
        outline.running = false
        if (!Config.s.outline) { Qt.callLater(() => root.useMaps(["no-outline"])) }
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
    function apply(choice) {
        if (!choice) return
        if (choice.kind === "scene") {
            if (current.kind === "scene") return
            store.setText("scene")
            Scene.override = null
            const d = { kind: "scene", path: "" }
            current = d
            announce(d, Scene.colD, "", "")
        } else {
            if (current.kind === "image" && current.path === choice.path) return
            store.setText(choice.path)
            palettise(choice.path, true)
        }
    }
    function applyPath(path) { apply(path === "scene" ? { kind: "scene" } : { kind: "image", path: path }) }
}
