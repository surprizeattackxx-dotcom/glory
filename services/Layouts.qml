pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Window layouts (idea: Omarchy's saved layouts). Save where every window lives (workspace, monitor, and size/position for floating ones),
// restore later. Matching is by app class, then window title; apps that aren't running are reported, never launched.
// Tiled windows are put back on their workspace; their order inside a tiled workspace is up to Hyprland.
//   Spotlight:  / layout save <name>  |  / layout   (restore, Enter)  |  / layout delete
// Stored in ~/.local/state/glory-layouts.json: { name: { at, windows: [{ cls, title, ws, mon, x, y, w, h, floating }] } }
Singleton {
    id: root
    property var layouts: ({})
    property string pendingName: ""
    property string pendingMode: ""              // "save" | "restore"

    function persist() { file.setText(JSON.stringify(layouts, null, 1)) }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/glory-layouts.json"
        printErrors: false
        onLoaded: { try { root.layouts = JSON.parse(text()) } catch (e) {} }
    }
    readonly property var names: Object.keys(layouts).sort((a, b) => layouts[b].at - layouts[a].at)

    function save(name) { name = (name || "").trim(); if (!name || snap.running) return false; pendingName = name; pendingMode = "save"; snap.running = true; return true }
    function restore(name) { if (!layouts[name] || snap.running) return false; pendingName = name; pendingMode = "restore"; snap.running = true; return true }
    function remove(name) { if (!layouts[name]) return false; const l = Object.assign({}, layouts); delete l[name]; layouts = l; persist(); return true }

    Process {
        id: snap
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let cl = []
                try { cl = JSON.parse(text) } catch (e) { return }
                cl = cl.filter(c => c.mapped && c.workspace && c.workspace.id !== -1 && !c.class.startsWith("glory"))
                if (root.pendingMode === "save") root.doSave(cl); else root.doRestore(cl)
            }
        }
    }
    readonly property var monName: ({})
    function wsTarget(c) { return c.workspace.name.startsWith("special:") ? "'" + c.workspace.name + "'" : String(c.workspace.id) }

    function doSave(cl) {
        const w = cl.map(c => ({ cls: c.class, title: c.title.slice(0, 80), ws: c.workspace.name.startsWith("special:") ? c.workspace.name : c.workspace.id,
                                 mon: c.monitor, x: c.at[0], y: c.at[1], w: c.size[0], h: c.size[1], floating: c.floating }))
        const l = Object.assign({}, layouts); l[pendingName] = { at: Date.now(), windows: w }; layouts = l; persist()
        Island.splash("\uf2d2", "Layout saved", pendingName + "  ·  " + w.length + " windows", "ok", -1, 2500)
    }

    // each saved window claims at most one live window; exact title match wins over a same-class match
    function doRestore(cl) {
        const lay = layouts[pendingName]; if (!lay) return
        const free = cl.slice(); let moved = 0, missing = []
        const take = (sw) => {
            let i = free.findIndex(c => c.class === sw.cls && c.title.slice(0, 80) === sw.title)
            if (i < 0) i = free.findIndex(c => c.class === sw.cls)
            return i < 0 ? null : free.splice(i, 1)[0]
        }
        for (const sw of lay.windows) {
            const c = take(sw)
            if (!c) { missing.push(sw.cls); continue }
            const a = "'address:" + c.address + "'"
            const ws = typeof sw.ws === "string" ? "'" + sw.ws + "'" : sw.ws
            if (c.workspace.id !== (typeof sw.ws === "number" ? sw.ws : c.workspace.id) || c.workspace.name !== String(sw.ws))
                Hyprland.dispatch("hl.dsp.window.move({ workspace = " + ws + ", silent = true, window = " + a + " })")
            if (sw.floating) {
                if (!c.floating) Hyprland.dispatch("hl.dsp.window.float({ action = 'enable', window = " + a + " })")
                Hyprland.dispatch("hl.dsp.window.resize({ x = " + sw.w + ", y = " + sw.h + ", exact = true, window = " + a + " })")
                Hyprland.dispatch("hl.dsp.window.move({ x = " + sw.x + ", y = " + sw.y + ", exact = true, window = " + a + " })")
            } else if (c.floating) Hyprland.dispatch("hl.dsp.window.float({ action = 'disable', window = " + a + " })")
            moved++
        }
        Island.splash("\uf2d2", "Layout restored", pendingName + "  ·  " + moved + " windows" + (missing.length ? "  ·  not running: " + missing.filter((x, i, a) => a.indexOf(x) === i).join(", ") : ""), missing.length ? "warn" : "ok", -1, 4000)
    }

    IpcHandler {
        target: "layout"
        function save(name: string): bool { return root.save(name) }
        function restore(name: string): bool { return root.restore(name) }
        function remove(name: string): bool { return root.remove(name) }
        function list(): string { return JSON.stringify(root.names.map(n => ({ name: n, windows: root.layouts[n].windows.length, at: root.layouts[n].at }))) }
    }
}
