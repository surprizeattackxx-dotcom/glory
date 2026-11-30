pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The file shelf: drop files on the pill to park them, drag them back out later.
// Idea: Tide-island FileShelf / Panacea file absorb; reimplemented. Kept in memory
// and in ~/.cache/glory/shelf.json so it survives a reload.
Singleton {
    id: root
    property var items: []             // [{ path, name, image }]
    signal gulped()

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.cache/glory/shelf.json"
        printErrors: false
        onLoaded: { try { root.items = JSON.parse(text()) } catch (e) {} }
    }
    function save() { file.setText(JSON.stringify(items)) }

    function add(urls) {
        const list = Array.isArray(urls) ? urls : [urls]
        let changed = false
        const now = items.slice()
        for (let u of list) {
            u = String(u).trim()
            if (!u) continue
            const p = decodeURIComponent(u.replace(/^file:\/\//, ""))
            if (!p.startsWith("/") || now.some(i => i.path === p)) continue
            now.unshift({ path: p, name: p.split("/").pop(), image: /\.(png|jpe?g|gif|webp|bmp|svg)$/i.test(p) })
            changed = true
        }
        if (changed) { items = now.slice(0, 24); save(); gulped() }
    }
    function remove(path) { items = items.filter(i => i.path !== path); save() }
    function clear() { items = []; save() }

    IpcHandler {
        target: "shelf"
        function add(path: string): void { root.add([path]) }
        function clear(): void { root.clear() }
        function list(): string { return root.items.map(i => i.path).join("\n") }
    }
}
