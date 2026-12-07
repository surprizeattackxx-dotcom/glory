pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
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
    // one stable colour per app (idea: ActivSpot): the app name picks the hue, saturation and lightness stay the theme's own, so it never clashes with the palette
    function accentFor(app) {
        if (!Config.s.notifAppColor) return Theme.primary
        let h = 0
        const s = (app || "System").toLowerCase()
        for (let i = 0; i < s.length; i++) h = (s.charCodeAt(i) + ((h << 5) - h)) | 0
        const p = Theme.primary
        return Qt.hsla((Math.abs(h) % 360) / 360, Math.max(0.45, p.hslSaturation), Math.min(0.72, Math.max(0.55, p.hslLightness)), 1)
    }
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
    function save() { file.setText(JSON.stringify(history.map(n => Object.assign({}, n, { actions: [] })))) }
    function markRead() { if (unread) { history = history.map(n => n.read ? n : Object.assign({}, n, { read: true })); save() } }
    function remove(id) {
        const item = history.find(n => n.id === id)
        if (item?.srvId) release(item.srvId, true)
        history = history.filter(n => n.id !== id)
        save()
    }
    function clearAll() {
        for (const id of Object.keys(live)) release(Number(id), true)
        history = []; save(); dismissAll()
        if (!own && Desk.hasNoctalia) Quickshell.execDetached([Desk.noctalia, "msg", "notification-clear-history"])
    }
    readonly property int count: waiting.length
    property bool hold: false             // hovering the island keeps it up
    property int serial: 0
    property int liveRev: 0               // bumped whenever `live` changes so QML bindings re-evaluate
    property real lastT: 0

    readonly property bool want: Config.s.notifIsland && !Desk.dnd
    readonly property bool own: Config.s.ownNotifs
    readonly property var muted: ["glory", "hermes-glory"]

    function isCall(n) {
        if (!n) return false
        const s = String(n.title ?? "") + " " + String(n.body ?? "")
        return /\b(incoming\s+(video\s+|voice\s+|audio\s+)?(call|chat)|is\s+calling\s+you|calling\s+you|video\s+call|voice\s+call)\b/i.test(s)
    }

    function lifeMs(n) {
        if (isCall(n)) return 30000
        const base = (n.urgency >= 2 || (n.actions ?? []).length > 0) ? Math.max(12000, Config.s.notifMs) : Config.s.notifMs
        return Math.round(base * (1 + Math.min(n.body.length, 220) / 400))
    }

    function findWindow(n) {
        if (!n) return null
        const stop = { com: 1, org: 1, net: 1, io: 1, app: 1, browser: 1, desktop: 1, client: 1, system: 1, preferences: 1, dialog: 1, icon: 1, logo: 1, notify: 1, send: 1 }
        const rawIds = [String(n.desktopEntry ?? ""), String(n.app ?? "")]
        const ico = String(n.icon ?? "")
        if (ico && !ico.startsWith("/") && !ico.startsWith("file://") && !ico.startsWith("image://")) rawIds.push(ico)
        const exacts = []
        const tokens = []
        for (const r of rawIds) {
            const low = r.trim().toLowerCase()
            if (!low) continue
            exacts.push(low)
            for (const tok of low.split(/[.\-_/\s]+/)) {
                if ((tok.length >= 4 || tok === "obs" || tok === "mpv" || tok === "arc") && !stop[tok] && tokens.indexOf(tok) < 0)
                    tokens.push(tok)
            }
        }
        if (tokens.length === 0 && exacts.length === 0) return null

        // Extract site/domain hints from body/title (e.g. "www.facebook.com" -> "facebook") to pick the right browser window
        const sites = []
        const txt = (String(n.body ?? "") + " " + String(n.title ?? "")).toLowerCase()
        const re = /(?:https?:\/\/)?(?:www\.)?([a-z0-9-]+)\.(?:com|org|net|io|gg|tv|app|co|me|dev)\b/g
        let m
        while ((m = re.exec(txt)) !== null) {
            if (m[1] && m[1].length >= 3 && sites.indexOf(m[1]) < 0) sites.push(m[1])
        }

        const tops = Hyprland.toplevels.values
        let best = null, bestScore = 0, bestHist = 1e9
        for (let i = 0; i < tops.length; i++) {
            const t = tops[i]
            const ipc = t?.lastIpcObject
            const addr = ipc?.address ?? ""
            if (!addr || ipc?.mapped === false || ipc?.hidden === true) continue
            const cls = String(ipc?.class ?? t.wayland?.appId ?? "").toLowerCase()
            const initCls = String(ipc?.initialClass ?? "").toLowerCase()
            const title = String(ipc?.title ?? "").toLowerCase()
            let score = 0
            for (const ex of exacts) {
                if (cls === ex || initCls === ex) score = Math.max(score, 30)
            }
            for (const tok of tokens) {
                if (cls.indexOf(tok) >= 0 || initCls.indexOf(tok) >= 0) score = Math.max(score, 15)
            }
            if (score === 0) continue
            for (const s of sites) {
                if (title.indexOf(s) >= 0) score += 50
            }
            const hist = typeof ipc?.focusHistoryID === "number" ? ipc.focusHistoryID : 999
            if (score > bestScore || (score === bestScore && hist < bestHist)) {
                bestScore = score
                bestHist = hist
                best = { address: addr, cls: String(ipc?.class ?? ""), title: String(ipc?.title ?? "") }
            }
        }
        return best
    }

    function focusWindow(n) {
        const w = findWindow(n)
        if (!w) return false
        Hyprland.dispatch("hl.dsp.focus({ window = 'address:" + w.address + "' })")
        return true
    }

    function push(n) {
        if (!n.title && !n.body) return false
        const key = n.app + "|" + n.title + "|" + n.body
        const now = Date.now()
        if (history[0] && history[0].key === key && now - history[0].t < 1500) return false    // duplicate burst
        n = Object.assign({ id: now * 100 + (++serial % 100), key: key, t: now, read: false }, n)
        // in-memory history keeps actions + srvId while live; save() strips actions when persisting to disk
        history = [Object.assign({}, n, { image: String(n.image ?? "").startsWith("image://") ? "" : (n.image ?? "") })].concat(history).slice(0, 200)
        save()
        const show_ = Config.s.notifIsland && (!Desk.dnd || (own && n.urgency >= 2))
        if (!show_ || muted.indexOf(n.app.toLowerCase()) >= 0) return true
        if (!current) show(n)
        else if (current.app === n.app && current.title === n.title) show(n)        // same thread: update in place
        else { waiting = waiting.concat([n]).slice(-5) }
        return true
    }
    function shouldKeep(srvId) {
        const o = srvId ? live[srvId] : null
        return !!(o && (o.resident || rawActions(o).length > 0))
    }
    function show(n) {
        if (current && current.srvId && current.srvId !== n.srvId && !shouldKeep(current.srvId)) release(current.srvId, false)
        current = n; life.interval = lifeMs(n); life.restart()
    }
    function advance() {
        if (waiting.length) { const n = waiting[0]; waiting = waiting.slice(1); show(n) }
        else current = null
    }
    function next() { if (current?.srvId && !shouldKeep(current.srvId)) release(current.srvId, false); advance() }          // timed out
    function dismiss() { life.stop(); if (current?.srvId && !shouldKeep(current.srvId)) release(current.srvId, true); advance() }   // swiped away
    function dismissAll() {
        life.stop()
        for (const n of [current].concat(waiting)) if (n?.srvId && !shouldKeep(n.srvId)) release(n.srvId, true)
        waiting = []; current = null
    }

    // ---- the daemon (ownNotifs) -------------------------------------------------
    property var live: ({})                // server id -> Notification, kept while shown/waiting or while actionable in history
    function rawActions(o) {
        const list = o?.actions
        if (!list) return []
        const out = []
        for (let i = 0; i < list.length; i++) out.push(list[i])
        return out
    }
    function release(id, byUser) {
        const o = live[id]
        if (!o) return
        delete live[id]
        liveRev++
        if (byUser) o.dismiss(); else o.expire()
    }
    function fromServer(n) {
        n.tracked = true
        const id = n.id
        live[id] = n
        liveRev++
        n.closed.connect(() => {
            if (!root.live[id]) return
            delete root.live[id]
            root.liveRev++
            if (root.current?.srvId === id) { life.stop(); root.advance() }
            else root.waiting = root.waiting.filter(w => w.srvId !== id)
        })   // the app closed it
        const acts = rawActions(n).map(a => ({ key: String(a.identifier ?? ""), label: String(a.text ?? "") }))
        const kept = push({ srvId: id, app: n.appName, desktopEntry: String(n.desktopEntry ?? ""), icon: n.appIcon, title: n.summary,
               body: String(n.body ?? "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim(),
               urgency: n.urgency === NotificationUrgency.Critical ? 2 : (n.urgency === NotificationUrgency.Low ? 0 : 1),
               image: String(n.image ?? ""),
               actions: acts })
        if (!kept) { release(id, false); return }
        if (current?.srvId !== id && !waiting.some(w => w.srvId === id) && !shouldKeep(id)) release(id, false)        // never shown and not actionable
    }
    function actionOf(n, key) {
        const o = n?.srvId ? live[n.srvId] : null
        return rawActions(o).find(a => String(a.identifier) === key) ?? null
    }
    function isLive(n) { void liveRev; return own && !!(n?.srvId && live[n.srvId]) }
    function actionsOf(n) {
        void liveRev
        if (!n) return []
        const call = isCall(n)
        if (own) {
            const isAlive = !!(n.srvId && live[n.srvId])
            if (isAlive) {
                const out = []
                for (const a of (n.actions ?? [])) {
                    if (a.key === "default") {
                        const raw = String(a.label ?? "").trim()
                        const lbl = (call && (!raw || /^(activate|open|default)$/i.test(raw))) ? "Answer" : (raw || "Open")
                        out.unshift({ key: "default", label: lbl })
                    } else if (call && a.key === "settings") {
                        continue   // hide Chromium's generic "Settings" clutter during incoming calls
                    } else if (a.label) {
                        out.push(a)
                    }
                }
                if (out.length > 0) return out
                if (findWindow(n)) return [{ key: "__focus__", label: call ? "Answer" : "Open" }]
                return []
            }
            return []
        }
        const d = defaultOf(n)
        if (d) return [{ key: "default", label: call ? "Answer" : (d.label || "Open") }]
        if (current?.id === n.id && findWindow(n)) return [{ key: "__focus__", label: call ? "Answer" : "Open" }]
        return []
    }
    function hasDefaultOrSingle(n) {
        const acts = actionsOf(n)
        return acts.length === 1 || acts.some(a => a.key === "default" || a.key === "__focus__")
    }
    function otherActions(n) { return actionsOf(n).filter(a => a.key !== "default" && a.key !== "__focus__") }
    LazyLoader {
        active: root.own
        NotificationServer {
            actionsSupported: true
            persistenceSupported: true
            bodySupported: true
            bodyMarkupSupported: false
            imageSupported: true
            onNotification: n => root.fromServer(n)
        }
    }
    // the real notification lives in Noctalia, which only runs the DEFAULT action of the NEWEST one
    // (other actions such as Reply can't be triggered from outside the daemon)
    function defaultOf(n) {
        void liveRev
        if (own) {
            if (!n?.srvId || !live[n.srvId]) return null
            return (n.actions ?? []).find(a => a.key === "default") ?? null
        }
        return n && history[0] && history[0].id === n.id ? (n.actions ?? []).find(a => a.key === "default") ?? null : null
    }
    function invokeFor(n, key) {
        if (!n) return false
        if (key === "__focus__") {
            const ok = focusWindow(n)
            if (current?.id === n.id) dismiss()
            return ok
        }
        if (own) {
            const o = n.srvId ? live[n.srvId] : null
            if (!o) return false
            let k = typeof key === "string" ? key : ""
            if (!k) {
                const acts = actionsOf(n)
                const def = acts.find(a => a.key === "default" || a.key === "__focus__")
                if (def) k = def.key
                else if (acts.length === 1) k = acts[0].key
                else return false
            }
            if (k === "__focus__") {
                const ok = focusWindow(n)
                if (current?.id === n.id) dismiss()
                return ok
            }
            const a = actionOf(n, k)
            if (!a) return false
            const resident = !!o.resident
            a.invoke()
            // Hyprland has focus_on_activate = false, so also focus the app's window when activating/answering
            if (/^(default|settings|answer|accept|join|activate)$/i.test(k)) focusWindow(n)
            if (!resident && current?.srvId === n.srvId) { life.stop(); advance() }
            return true
        }
        if (Desk.hasNoctalia && defaultOf(n)) {
            invokeP.running = true
            focusWindow(n)
            if (current?.id === n.id) dismiss()
            return true
        }
        return false
    }
    function invoke(key) {
        if (!current) return false
        if (typeof key === "string") return invokeFor(current, key)
        if (invokeFor(current)) return true
        // clicking a non-actionable toast still dismisses it; multi-choice prompts stay up so you don't accidentally drop them
        if (actionsOf(current).length === 0) dismiss()
        return false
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
        // test hooks: a fake notification from any app name, and removing the fakes again from the history
        function testapp(app: string, title: string): void { root.push({ app: app, icon: "", title: title, body: "colour test", urgency: 1, image: "", actions: [] }) }
        function forget(app: string): int { const n = root.history.length; root.history = root.history.filter(h => !(h.app === app && h.body === "colour test")); root.save(); return n - root.history.length }
        function invoke(key: string): void { root.invoke(key) }
        function clear(): void { root.dismissAll() }
        function wipe(): void { root.clearAll() }
        function state(): string { return JSON.stringify({ cur: root.current?.title ?? "", waiting: root.count, hist: root.history.length, unread: root.unread, live: Object.keys(root.live).length }) }
    }
}
