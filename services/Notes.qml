pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Quick notes, saved to ~/.local/share/glory/notes.json.
// Spotlight "+text" adds one; the pill's Notes state lists, checks and edits them.
Singleton {
    id: root
    readonly property string path: Quickshell.env("HOME") + "/.local/share/glory/notes.json"
    property var items: []             // [{ id, text, done, t }]
    readonly property int open: items.filter(n => !n.done).length

    FileView {
        id: file
        path: root.path
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.items = JSON.parse(text()) } catch (e) {} }
        onLoadFailed: { Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/share/glory"]) }
    }
    function save() { file.setText(JSON.stringify(items, null, 1)) }

    function add(text) {
        const t = (text ?? "").trim()
        if (!t) return
        items = [{ id: Date.now(), text: t, done: false, t: Date.now() }].concat(items)
        save()
    }
    function toggle(id) { items = items.map(n => n.id === id ? Object.assign({}, n, { done: !n.done }) : n); save() }
    function edit(id, text) { items = items.map(n => n.id === id ? Object.assign({}, n, { text: text }) : n); save() }
    function remove(id) { items = items.filter(n => n.id !== id); save() }
    function clearDone() { items = items.filter(n => !n.done); save() }

    IpcHandler {
        target: "notes"
        function add(text: string): void { root.add(text) }
        function list(): string { return root.items.map(n => (n.done ? "[x] " : "[ ] ") + n.text).join("\n") }
    }
}
