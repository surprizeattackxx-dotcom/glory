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
    signal requested(var desc, color ember)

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
    ColorQuantizer { id: quant; depth: 3; rescaleSize: 96 }
    Connections {
        target: quant
        function onColorsChanged() {
            if (!root.pending || quant.colors.length === 0) return
            const d = root.pending; root.pending = null
            const pal = root.derive(quant.colors)
            Scene.override = pal
            if (root.first) { root.first = false; return }
            root.current = d
            root.requested(d, pal.ember)
        }
    }
    function palettise(path, announce) {
        pending = { kind: "image", path: path }
        first = !announce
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
            requested(d, Scene.colD)
        } else {
            if (current.kind === "image" && current.path === choice.path) return
            store.setText(choice.path)
            palettise(choice.path, true)
        }
    }
    function applyPath(path) { apply(path === "scene" ? { kind: "scene" } : { kind: "image", path: path }) }
}
