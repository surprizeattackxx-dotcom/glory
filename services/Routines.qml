pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Scheduled routines: "every weekday at 08:00, research X". Each one is a background task (Claude with web search only, no desktop access)
// whose answer lands in ~/Documents/GLORY Tasks and the Shelf. Last result is always visible, so nothing fails silently.
//   Spotlight:  / every weekdays 08:00 brief me on today's tech news     |   / routines   |   / routines delete
// Stored in ~/.local/state/glory-routines.json: [{ id, task, time "HH:MM", days [0-6, Sunday=0], on, last: {at, ok, path, why} }]
Singleton {
    id: root
    property var items: []
    property bool loaded: false
    readonly property var dayNames: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    function save() { file.setText(JSON.stringify(items, null, 1)) }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/glory-routines.json"
        printErrors: false
        onLoaded: { try { root.items = JSON.parse(text()) } catch (e) {} root.loaded = true; Qt.callLater(root.check) }
        onLoadFailed: root.loaded = true
    }

    // "weekdays" | "weekends" | "daily" | "mon,wed,fri"  ->  [0-6] or null
    function parseDays(w) {
        w = (w || "").toLowerCase()
        if (w === "daily" || w === "everyday" || w === "day") return [0, 1, 2, 3, 4, 5, 6]
        if (w === "weekdays") return [1, 2, 3, 4, 5]
        if (w === "weekends") return [0, 6]
        const out = []
        for (const t of w.split(/[,\s]+/)) { const i = dayNames.findIndex(d => d.toLowerCase() === t.slice(0, 3)); if (i < 0) return null; if (out.indexOf(i) < 0) out.push(i) }
        return out.length ? out : null
    }
    function daysText(d) {
        const k = d.slice().sort().join()
        return k === "0,1,2,3,4,5,6" ? "daily" : k === "1,2,3,4,5" ? "weekdays" : k === "0,6" ? "weekends" : d.slice().sort().map(i => dayNames[i]).join(" ")
    }
    // text: "<days> <HH:MM> <task>"
    function add(text) {
        const m = (text || "").trim().match(/^(\S+)\s+(\d{1,2}):(\d{2})\s+(.+)$/)
        const days = m ? parseDays(m[1]) : null
        if (!m || !days || +m[2] > 23 || +m[3] > 59) return "format: <daily|weekdays|weekends|mon,wed> <HH:MM> <task>"
        const r = { id: Date.now().toString(36), task: m[4].trim(), time: ("0" + m[2]).slice(-2) + ":" + m[3], days: days, on: true, last: null }
        items = items.concat([r]); save()
        Island.splash("\uf017", "Routine added", daysText(days) + " " + r.time, "ok", -1, 2500)
        return "added " + r.id
    }
    function find(key) { return items.find(r => r.id === key || r.task.toLowerCase().indexOf((key || "").toLowerCase()) >= 0) }
    function remove(key) { const r = find(key); if (!r) return false; items = items.filter(x => x !== r); save(); return true }
    function toggle(key) { const r = find(key); if (!r) return false; patch(r.id, { on: !r.on }); return true }
    function patch(id, ch) { items = items.map(r => r.id === id ? Object.assign({}, r, ch) : r); save() }
    function run(key) { const r = find(key); if (!r) return false; start(r); return true }
    function start(r) { patch(r.id, { last: { at: Date.now(), ok: null, path: "", why: "running" } }); Agent.bg(r.task, r.id) }

    function ago(t) {
        const m = Math.round((Date.now() - t) / 60000)
        return m < 1 ? "just now" : m < 90 ? m + " min ago" : m < 2880 ? Math.round(m / 60) + " h ago" : Math.round(m / 1440) + " days ago"
    }
    function status(r) {
        if (!r.on) return "paused"
        if (!r.last) return "never ran"
        return r.last.ok === null ? "running or queued" : r.last.ok ? "ok " + ago(r.last.at) : "FAILED " + ago(r.last.at) + (r.last.why ? " (" + r.last.why + ")" : "")
    }

    // due = today is one of its days, its time has passed, and it hasn't run since that time (catches up if GLORY was off, up to 3 h late)
    function check() {
        if (!loaded) return
        const now = new Date()
        for (const r of items) {
            if (!r.on || r.days.indexOf(now.getDay()) < 0) continue
            const [h, mi] = r.time.split(":").map(Number)
            const due = new Date(now.getFullYear(), now.getMonth(), now.getDate(), h, mi).getTime()
            if (now.getTime() < due || now.getTime() - due > 3 * 3600 * 1000) continue
            if (r.last && r.last.at >= due) continue
            console.info("routines: running", r.task.slice(0, 40))
            start(r)
        }
    }
    Timer { interval: 20000; repeat: true; running: root.loaded; onTriggered: root.check() }

    Connections {
        target: Agent
        function onBgDone(rid, ok, path) {
            if (!rid) return
            const r = root.items.find(x => x.id === rid); if (!r) return
            root.patch(rid, { last: { at: Date.now(), ok: ok, path: path, why: ok ? "" : (Agent.bgCancelled ? "cancelled" : "failed") } })
        }
    }

    IpcHandler {
        target: "routine"
        function add(text: string): string { return root.add(text) }
        function list(): string { return JSON.stringify(root.items.map(r => ({ id: r.id, task: r.task, when: root.daysText(r.days) + " " + r.time, status: root.status(r) }))) }
        function run(key: string): bool { return root.run(key) }
        function remove(key: string): bool { return root.remove(key) }
        function toggle(key: string): bool { return root.toggle(key) }
        function check(): void { root.check() }
    }
}
