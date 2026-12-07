pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.core

// Notification island feed and, when Settings → Config "ownNotifs" is on, the notification daemon itself.
//   ownNotifs off (default): Noctalia owns org.freedesktop.Notifications; this only watches Notify calls (read-only).
//   ownNotifs on : GLORY claims the name (Noctalia's `enable_daemon` must be false), so every action button works,
//                  notifications close properly, and DND / history are GLORY's. scripts/cutover.sh flips both sides.
Singleton {
    id: root
    // the one being shown, plus the ones waiting behind it
    property var current: null            // { id, app, icon, title, body, urgency, t }
    property var waiting: []
    property var history: []              // newest first, kept on disk (last 200): { id, app, icon, title, body, urgency, image, t, read }
    // one stable colour per app (idea: ActivSpot): the app name picks the hue, saturation and lightness stay the theme's own, so it never clashes with the palette
    function accentFor(app) {
        if (!Config.s.notifAppColor) return Theme.primary
        let h = 0
        const s = (app || "System").toLowerCase()
        for (let i = 0; i < s.length; i++) h = (s.charCodeAt(i) + ((h << 5) - h)) | 0
        const p = Theme.primary
        return Qt.hsla((Math.abs(h) % 360) / 360, Math.max(0.45, p.hslSaturation), Math.min(0.72, Math.max(0.55, p.hslLightness)), 1)
    }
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
        if (!own && Desk.hasNoctalia) Quickshell.execDetached([Desk.noctalia, "msg", "notification-clear-history"])
    }
    readonly property int count: waiting.length
    property bool hold: false             // hovering the island keeps it up
    property int serial: 0
    property real lastT: 0

    readonly property bool want: Config.s.notifIsland && !Desk.dnd
    readonly property bool own: Config.s.ownNotifs
    readonly property var muted: ["glory", "hermes-glory"]

    function lifeMs(n) { return Math.round((n.urgency >= 2 ? 12000 : Config.s.notifMs) * (1 + Math.min(n.body.length, 220) / 400)) }

    function push(n) {
        if (!n.title && !n.body) return
        const key = n.app + "|" + n.title + "|" + n.body
        const now = Date.now()
        if (history[0] && history[0].key === key && now - history[0].t < 1500) return    // duplicate burst
        n = Object.assign({ id: now * 100 + (++serial % 100), key: key, t: now, read: false }, n)
        // history keeps no live handles: image:// urls die with the notification, actions can't be invoked later
        history = [Object.assign({}, n, { image: String(n.image ?? "").startsWith("image://") ? "" : (n.image ?? ""), actions: [] })].concat(history).slice(0, 200)
        save()
        const show_ = Config.s.notifIsland && (!Desk.dnd || (own && n.urgency >= 2))
        if (!show_ || muted.indexOf(n.app.toLowerCase()) >= 0) return
        if (!current) show(n)
        else if (current.app === n.app && current.title === n.title) show(n)        // same thread: update in place
        else { waiting = waiting.concat([n]).slice(-5) }
    }
    function show(n) {
        if (current && current.srvId && current.srvId !== n.srvId) release(current.srvId, false)
        current = n; life.interval = lifeMs(n); life.restart()
    }
    function advance() {
        if (waiting.length) { const n = waiting[0]; waiting = waiting.slice(1); show(n) }
        else current = null
    }
    function next() { if (current?.srvId) release(current.srvId, false); advance() }          // timed out
    function dismiss() { life.stop(); if (current?.srvId) release(current.srvId, true); advance() }   // swiped away
    function dismissAll() {
        life.stop()
        for (const n of [current].concat(waiting)) if (n?.srvId) release(n.srvId, true)
        waiting = []; current = null
    }

    // ---- the daemon (ownNotifs) -------------------------------------------------
    property var live: ({})                // server id -> Notification, only while it is on screen or waiting
    function release(id, byUser) {
        const o = live[id]
        if (!o) return
        delete live[id]
        if (byUser) o.dismiss(); else o.expire()
    }
    function fromServer(n) {
        n.tracked = true
        const id = n.id
        live[id] = n
        n.closed.connect(() => { if (!root.live[id]) return; delete root.live[id]; if (root.current?.srvId === id) root.advance() })   // the app closed it
        push({ srvId: id, app: n.appName, icon: n.appIcon, title: n.summary,
               body: String(n.body ?? "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim(),
               urgency: n.urgency === NotificationUrgency.Critical ? 2 : (n.urgency === NotificationUrgency.Low ? 0 : 1),
               image: String(n.image ?? ""),
               actions: (n.actions ?? []).map(a => ({ key: a.identifier, label: a.text })) })
        if (current?.srvId !== id && !waiting.some(w => w.srvId === id)) release(id, false)        // never shown: done with it
    }
    function actionOf(n, key) { return live[n?.srvId]?.actions?.find(a => a.identifier === key) ?? null }
    function otherActions(n) { return own ? (n?.actions ?? []).filter(a => a.key !== "default" && a.label).slice(0, 1) : [] }
    LazyLoader {
        active: root.own
        NotificationServer {
            actionsSupported: true
            bodySupported: true
            bodyMarkupSupported: false
            imageSupported: true
            onNotification: n => root.fromServer(n)
        }
    }
    // the real notification lives in Noctalia, which only runs the DEFAULT action of the NEWEST one
    // (other actions such as Reply can't be triggered from outside the daemon)
    function defaultOf(n) {
        if (own) return n ? (n.actions ?? []).find(a => a.key === "default") ?? null : null
        return n && history[0] && history[0].id === n.id ? (n.actions ?? []).find(a => a.key === "default") ?? null : null
    }
    function invoke(key) {
        const k = typeof key === "string" ? key : "default"
        if (own) { const a = actionOf(current, k); if (a) a.invoke() }
        else if (Desk.hasNoctalia && defaultOf(current)) invokeP.running = true
        dismiss()
    }

    Timer { id: life; onTriggered: if (root.hold) restart(); else root.next() }
    onWantChanged: if (!want) dismissAll()

    Process { id: invokeP; command: [Desk.noctalia, "msg", "notification-invoke-latest"] }

    Process {
        running: Config.s.notifIsland && !root.own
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
        function invoke(key: string): void { root.invoke(key) }
        function clear(): void { root.dismissAll() }
        function wipe(): void { root.history = []; root.save(); root.dismissAll() }
        function state(): string { return JSON.stringify({ cur: root.current?.title ?? "", waiting: root.count, hist: root.history.length, unread: root.unread }) }
    }
}
        // test hooks: a fake notification from any app name, and removing the fakes again from the history
        function testapp(app: string, title: string): void { root.push({ app: app, icon: "", title: title, body: "colour test", urgency: 1, image: "", actions: [] }) }
        function forget(app: string): int { const n = root.history.length; root.history = root.history.filter(h => !(h.app === app && h.body === "colour test")); root.save(); return n - root.history.length }
