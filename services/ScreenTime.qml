pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

// Screen time (idea: ActivSpot's Focus Time): every few seconds the focused app gets the time, as long as you've
// touched the machine in the last 2 minutes (idle = not counted, a playing video holds an inhibitor and counts as watching).
// Stored per day in ~/.local/share/glory/screentime.json: { "2026-11-30": { "Brave": 3720, ... } }, 60 days kept.
Singleton {
    id: root
    readonly property int tick: 5
    property var days: ({})
    property int rev: 0                              // bumps on every change, for bindings

    function key(offset) { const d = new Date(); d.setDate(d.getDate() - (offset ?? 0)); return Qt.formatDate(d, "yyyy-MM-dd") }
    function nice(c) {
        if (!c) return ""
        let s = c.split(".").pop()                    // com.brave.Browser -> Browser
        s = s.replace(/[-_]+/g, " ")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }
    // [{ name, sec }] biggest first, for a day offset (0 = today)
    function apps(offset) {
        rev
        const d = days[key(offset)] ?? {}
        return Object.keys(d).map(n => ({ name: n, sec: d[n] })).sort((a, b) => b.sec - a.sec)
    }
    function total(offset) { rev; const d = days[key(offset)] ?? {}; let t = 0; for (const n in d) t += d[n]; return t }
    function fmt(sec) {
        const h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60)
        return h > 0 ? h + "h " + (m < 10 ? "0" : "") + m + "m" : (m > 0 ? m + "m" : Math.round(sec) + "s")
    }
    function add(offset, name, sec) {
        const k = key(offset), d = Object.assign({}, days)
        d[k] = Object.assign({}, d[k] ?? {}); d[k][name] = (d[k][name] ?? 0) + sec
        days = d; rev++
    }
    function forget(offset) { const d = Object.assign({}, days); delete d[key(offset)]; days = d; rev++; save() }

    property bool loaded: false
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/share/glory/screentime.json"
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text()), cur = root.days
                for (const k in cur) { saved[k] = saved[k] ?? {}; for (const n in cur[k]) saved[k][n] = Math.max(saved[k][n] ?? 0, cur[k][n]) }
                root.days = saved
            } catch (e) {}
            root.loaded = true; root.rev++
        }
        onLoadFailed: { root.loaded = true; Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/share/glory"]) }
    }
    function save() {
        // keep 60 days
        const keep = {}, now = Date.now()
        for (const k in days) if (now - new Date(k + "T12:00:00").getTime() < 60 * 86400000) keep[k] = days[k]
        days = keep
        file.setText(JSON.stringify(days))
    }
    Timer { interval: 60000; repeat: true; running: root.loaded; onTriggered: root.save() }
    Component.onDestruction: if (loaded) save()

    IdleMonitor { id: idle; timeout: 120; respectInhibitors: true }

    readonly property string appClass: (Hyprland.activeToplevel?.lastIpcObject?.class ?? Hyprland.activeToplevel?.wayland?.appId ?? "")
    property string now: ""                           // what is being counted right now ("" = nothing)
    Timer {
        interval: root.tick * 1000; repeat: true; running: root.loaded && Config.s.screenTime
        onRunningChanged: if (!running) root.now = ""
        onTriggered: {
            const n = root.nice(root.appClass)
            root.now = (!idle.isIdle && n) ? n : ""
            if (root.now) root.add(0, root.now, root.tick)
        }
    }

    IpcHandler {
        target: "screentime"
        function state(): string { return JSON.stringify({ now: root.now, today: root.total(0), apps: root.apps(0).slice(0, 5), idle: idle.isIdle, loaded: root.loaded }) }
        function add(offset: int, name: string, sec: int): void { root.add(offset, name, sec) }
        function forget(offset: int): void { root.forget(offset) }
    }
}
