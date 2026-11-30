pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Notification island feed. Noctalia owns org.freedesktop.Notifications (toasts, history, DND),
// so this never claims the name: it only watches Notify calls on the session bus (read-only)
// and hands them to the pill. Noctalia's own history/DND/toasts are untouched.
Singleton {
    id: root
    // the one being shown, plus the ones waiting behind it
    property var current: null            // { id, app, icon, title, body, urgency, t }
    property var waiting: []
    property var history: []              // newest first, kept on disk (last 200): { id, app, icon, title, body, urgency, image, t, read }
    readonly property int unread: history.filter(n => !n.read).length
    readonly property string path: Quickshell.env("HOME") + "/.local/share/glory/notifs.json"
    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: { try { const h = JSON.parse(text()); const fresh = root.history; root.history = fresh.concat(h.filter(o => !fresh.some(f => f.id === o.id))).slice(0, 200) } catch (e) {} }
        onLoadFailed: Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/share/glory"])
    }
    function save() { file.setText(JSON.stringify(history)) }
    function markRead() { if (unread) { history = history.map(n => n.read ? n : Object.assign({}, n, { read: true })); save() } }
    function remove(id) { history = history.filter(n => n.id !== id); save() }
    function clearAll() {
        history = []; save(); dismissAll()
        Quickshell.execDetached(["noctalia", "msg", "notification-clear-history"])
    }
    readonly property int count: waiting.length
    property bool hold: false             // hovering the island keeps it up
    property int serial: 0
    property real lastT: 0

    readonly property bool want: Config.s.notifIsland && !Desk.dnd
    readonly property var muted: ["glory", "hermes-glory"]

    function lifeMs(n) { return Math.round((n.urgency >= 2 ? 12000 : Config.s.notifMs) * (1 + Math.min(n.body.length, 220) / 400)) }

    function push(n) {
        if (!n.title && !n.body) return
        const key = n.app + "|" + n.title + "|" + n.body
        const now = Date.now()
        if (history[0] && history[0].key === key && now - history[0].t < 1500) return    // duplicate burst
        n = Object.assign({ id: now * 100 + (++serial % 100), key: key, t: now, read: false }, n)
        history = [n].concat(history).slice(0, 200)
        save()
        if (!want || muted.indexOf(n.app.toLowerCase()) >= 0) return
        if (!current) show(n)
        else if (current.app === n.app && current.title === n.title) show(n)        // same thread: update in place
        else { waiting = waiting.concat([n]).slice(-5) }
    }
    function show(n) { current = n; life.interval = lifeMs(n); life.restart() }
    function next() {
        if (waiting.length) { const n = waiting[0]; waiting = waiting.slice(1); show(n) }
        else current = null
    }
    function dismiss() { life.stop(); next() }
    function dismissAll() { life.stop(); waiting = []; current = null }
    // the real notification lives in Noctalia, which only runs the DEFAULT action of the NEWEST one
    // (other actions such as Reply can't be triggered from outside the daemon)
    function defaultOf(n) { return n && history[0] && history[0].id === n.id ? (n.actions ?? []).find(a => a.key === "default") ?? null : null }
    function invoke() { if (defaultOf(current)) invokeP.running = true; dismiss() }

    Timer { id: life; onTriggered: if (root.hold) restart(); else root.next() }
    onWantChanged: if (!want) dismissAll()

    Process { id: invokeP; command: ["noctalia", "msg", "notification-invoke-latest"] }

    Process {
        running: Config.s.notifIsland
        command: ["busctl", "--user", "monitor", "--json=short", "--match",
                  "type='method_call',interface='org.freedesktop.Notifications',member='Notify'"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const m = JSON.parse(line)
                    if (m.member !== "Notify") return
                    const d = m.payload.data
                    const hints = d[6] ?? {}
                    root.push({
                        app: String(d[0] ?? ""), icon: String(d[2] ?? ""),
                        title: String(d[3] ?? ""), body: String(d[4] ?? "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim(),
                        urgency: hints.urgency ? Number(hints.urgency.data) : 1,
                        actions: (d[5] ?? []).reduce((a, v, i, arr) => i % 2 === 0 ? a.concat([{ key: String(v), label: String(arr[i + 1] ?? "") }]) : a, []),
                        image: hints["image-path"] ? String(hints["image-path"].data) : ""
                    })
                } catch (e) {}
            }
        }
    }

    IpcHandler {
        target: "notifs"
        function test(title: string, body: string): void { root.push({ app: "Test", icon: "", title: title, body: body, urgency: 1, image: "", actions: [{ key: "default", label: "Open" }] }) }
        function clear(): void { root.dismissAll() }
        function wipe(): void { root.history = []; root.save(); root.dismissAll() }
        function state(): string { return JSON.stringify({ cur: root.current?.title ?? "", waiting: root.count, hist: root.history.length, unread: root.unread }) }
    }
}
