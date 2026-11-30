pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Countdown timers and stopwatches for the pill's live activities.
// Timers keep a wall-clock end time, so they never drift (idea: impasto TimerService).
Singleton {
    id: root

    // {id, kind: "timer"|"stopwatch", label, total, end, left, start, acc, paused}
    property var items: []
    property real now: Date.now()
    property int seq: 0

    Timer {
        interval: 250; repeat: true
        running: root.items.length > 0
        onTriggered: { root.now = Date.now(); root.check() }
    }

    // "25m" "1h30" "1h 30m" "90s" "1:30" "1:02:03" "t 10" "timer 5m" -> ms, or -1
    function parse(src) {
        let s = (src ?? "").trim().toLowerCase().replace(/^(t|timer)\s+/, "")
        if (!s) return -1
        let m = s.match(/^(\d+):(\d{1,2})(?::(\d{1,2}))?$/)
        if (m) return (m[3] !== undefined ? (+m[1] * 3600 + +m[2] * 60 + +m[3]) : (+m[1] * 60 + +m[2])) * 1000
        m = s.match(/^(?:(\d+(?:\.\d+)?)\s*h(?:ours?|rs?)?)?\s*(?:(\d+(?:\.\d+)?)\s*m(?:in(?:utes?|s)?)?)?\s*(?:(\d+)\s*s(?:ec(?:onds?|s)?)?)?$/)
        if (m && (m[1] || m[2] || m[3])) return Math.round(((+m[1] || 0) * 3600 + (+m[2] || 0) * 60 + (+m[3] || 0)) * 1000)
        m = s.match(/^(\d+)\s*h\s*(\d{1,2})$/)                 // 1h30
        if (m) return (+m[1] * 3600 + +m[2] * 60) * 1000
        m = (src ?? "").trim().toLowerCase().match(/^(?:t|timer)\s+(\d+)$/)   // "t 10" = minutes
        if (m) return +m[1] * 60000
        return -1
    }

    function fmt(ms) {
        const t = Math.max(0, Math.round(ms / 1000))
        const h = Math.floor(t / 3600), mi = Math.floor(t % 3600 / 60), se = t % 60
        const p = n => (n < 10 ? "0" : "") + n
        return h > 0 ? h + ":" + p(mi) + ":" + p(se) : mi + ":" + p(se)
    }
    function nice(ms) {            // "25m", "1h 30m", "90s"
        const t = Math.round(ms / 1000), h = Math.floor(t / 3600), mi = Math.floor(t % 3600 / 60), se = t % 60
        return [h ? h + "h" : "", mi ? mi + "m" : "", se ? se + "s" : ""].filter(x => x).join(" ") || "0s"
    }

    function startTimer(ms, label, focus) {
        now = Date.now()
        items = items.concat([{ id: ++seq, kind: "timer", label: label || nice(ms), total: ms, end: now + ms, left: ms, paused: false, focus: focus === true }])
    }
    function startStopwatch() {
        now = Date.now()
        items = items.concat([{ id: ++seq, kind: "stopwatch", label: "Stopwatch", start: now, acc: 0, paused: false }])
    }

    function left(it) { return it.paused ? it.left : Math.max(0, it.end - now) }
    function elapsed(it) { return it.paused ? it.acc : it.acc + (now - it.start) }
    function frac(it) { return it.kind === "timer" ? left(it) / Math.max(1, it.total) : (elapsed(it) % 60000) / 60000 }
    function text(it) { return fmt(it.kind === "timer" ? left(it) : elapsed(it)) }
    function urgent(it) { return it.kind === "timer" && !it.paused && left(it) <= 60000 }

    function toggle(id) {
        const t = Date.now()
        items = items.map(it => {
            if (it.id !== id) return it
            const c = Object.assign({}, it)
            if (c.kind === "timer") {
                if (c.paused) { c.end = t + c.left; c.paused = false } else { c.left = Math.max(0, c.end - t); c.paused = true }
            } else {
                if (c.paused) { c.start = t; c.paused = false } else { c.acc += t - c.start; c.paused = true }
            }
            return c
        })
        now = t
    }
    function cancel(id) { items = items.filter(it => it.id !== id) }

    IpcHandler {
        target: "timer"
        function start(spec: string): string { const ms = root.parse(spec); if (ms <= 0) return "bad duration"; root.startTimer(ms); return "ok " + root.nice(ms) }
        function stopwatch(): void { root.startStopwatch() }
        function clear(): void { root.items = [] }
        function list(): string { return root.items.map(it => it.kind + " " + root.text(it) + (it.paused ? " (paused)" : "")).join("\n") }
    }

    function check() {
        const done = items.filter(it => it.kind === "timer" && !it.paused && it.end <= now)
        if (!done.length) return
        items = items.filter(it => done.indexOf(it) < 0)
        for (const it of done) {
            if (it.focus) { Focus.done(); continue }
            Island.flash("\uf253", "Time's up", it.label + " timer")
            if (Config.s.timerSound && !Desk.dnd) Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"])
        }
    }
}
