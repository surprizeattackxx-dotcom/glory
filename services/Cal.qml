pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Calendar events from iCal feeds (Google Calendar: Settings -> your calendar -> "Secret address in iCal
// format"), parsed by scripts/ics.py. Also drives the "starting soon" reminder on the pill.
Singleton {
    id: root
    // "noctalia": the donnie/glory-calendar plugin exports Noctalia's synced calendar (Settings -> Calendar,
    // Google / CalDAV / ICS) to a JSON file we watch. "ical": scripts/ics.py reads feed links instead.
    readonly property bool viaNoctalia: Config.s.calSource === "noctalia"
    readonly property string noctaliaFile: Quickshell.env("HOME") + "/.cache/glory/noctalia-cal.json"
    property bool noctaliaOk: false          // the file exists and parsed
    readonly property bool wantsGoogle: Config.s.calSource === "google"       // chosen in Settings
    readonly property bool viaGoogle: wantsGoogle && GoogleCal.connected       // scripts/gcal.py: every calendar ticked in the Google account. Until connected, the iCal links keep working
    readonly property var sources: viaNoctalia || viaGoogle ? [] : (Config.s.calIcs ?? "").split(/[\s,]+/).filter(x => x)
    readonly property bool hasSource: viaNoctalia ? noctaliaOk : viaGoogle ? GoogleCal.connected : sources.length > 0
    property var rawEvents: []           // everything the feeds returned, sorted
    property var feeds: []               // [{ key, name, total, upcoming, error }] in the order of `sources`
    readonly property var palette: ["#8ab4f8", "#f28b82", "#81c995", "#fdd663", "#c58af9", "#78d9ec", "#ffa94d", "#f78fb3"]
    readonly property var meta: Config.s.calMeta ?? ({})            // { <feed key>: { color, on } }  (the key is a hash, never the secret link)
    function colorOf(key, i) { return meta[key]?.color || feeds[i]?.color || palette[i % palette.length] }
    function isOn(key) { return meta[key]?.on !== false }
    function setMeta(key, ch) { const m = Object.assign({}, meta); m[key] = Object.assign({}, m[key] ?? {}, ch); Config.s.calMeta = m }
    // what the rest of GLORY sees: only enabled calendars, each tinted with its colour; calendar names show once there are several
    readonly property var events: rawEvents.filter(e => !e.key || isOn(e.key)).map(e => {
        const i = feeds.findIndex(f => f.key === e.key)
        return i < 0 ? e : Object.assign({}, e, { color: e.color || colorOf(e.key, i), cal: feeds.length > 1 ? (feeds[i].name || "Calendar " + (i + 1)) : "" })
    })
    function removeFeed(i) { const s = sources.slice(); if (i < 0 || i >= s.length) return; s.splice(i, 1); Config.s.calIcs = s.join(" ") }
    property string error: ""
    property bool loading: false
    property real now: Date.now()
    readonly property string cache: Quickshell.env("HOME") + "/.cache/glory/cal.json"
    readonly property string py: Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python"

    FileView {
        id: nfile
        path: root.viaNoctalia ? root.noctaliaFile : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.rawEvents = j.events.map(e => ({ id: e.id, title: e.title || "(no title)", start: e.start, end: e.end, allDay: e.allDay, loc: e.loc ?? "", url: e.url ?? "", cal: e.cal ?? "", color: e.color ?? "" }))
                root.noctaliaOk = true
                root.error = ""
            } catch (e) { root.noctaliaOk = false; root.error = "couldn't read Noctalia's calendar export" }
        }
        onLoadFailed: { root.noctaliaOk = false; root.rawEvents = []; root.error = "Noctalia isn't exporting its calendar. Enable the donnie/glory-calendar plugin" }
    }
    function refresh() {
        if (viaNoctalia) {
            nfile.reload()
            if (Desk.hasNoctalia) Quickshell.execDetached([Desk.noctalia, "msg", "plugin", "donnie/glory-calendar:export", "all", "export"])
            return
        }
        if (!hasSource) { rawEvents = []; feeds = []; error = ""; Quickshell.execDetached(["rm", "-f", cache]); return }
        if (proc.running) return
        loading = true
        proc.command = viaGoogle ? [py, Quickshell.shellPath("scripts/gcal.py"), "events", "14", "75"] : [py, Quickshell.shellPath("scripts/ics.py"), "14", "75"].concat(sources)
        proc.running = true
    }
    onSourcesChanged: Qt.callLater(refresh)
    onViaGoogleChanged: Qt.callLater(refresh)
    Connections { target: GoogleCal; function onConnectedChanged() { if (root.viaGoogle) Qt.callLater(root.refresh) } }
    Timer { interval: 1800000; running: root.hasSource && !root.viaNoctalia; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { interval: 20000; running: true; repeat: true; onTriggered: { root.now = Date.now(); root.remind() } }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                try {
                    const j = JSON.parse(text)
                    root.rawEvents = j.events
                    root.feeds = j.feeds ?? []
                    root.error = j.errors.join("; ")
                    cacheF.setText(text)
                } catch (e) { root.error = "couldn't read the calendar feed" }
            }
        }
    }
    FileView {
        id: cacheF
        path: root.cache
        printErrors: false
        onLoaded: { try { if (root.hasSource && !root.rawEvents.length) { const j = JSON.parse(text()); root.rawEvents = j.events; root.feeds = j.feeds ?? [] } } catch (e) {} }
    }

    // ---- queries (local days) ----
    function dayStart(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() }
    function onDay(d) {
        const a = dayStart(d), b = a + 86400000
        return events.filter(e => e.start < b && (e.end > a || e.start >= a)).filter(e => !(e.allDay && e.end <= a))
            .sort((x, y) => (y.allDay - x.allDay) || x.start - y.start)
    }
    function countOn(d) { return onDay(d).length }
    // next timed event that hasn't ended, within a day and a half
    readonly property var next: events.find(e => !e.allDay && e.end > now && e.start < now + 36 * 3600000) ?? null
    function when(e) {
        const m = Math.round((e.start - now) / 60000)
        if (m <= 0) return "now"
        if (m < 60) return "in " + m + " min"
        const h = Math.floor(m / 60)
        return m < 720 ? "in " + h + "h" + (m % 60 ? " " + (m % 60) + "m" : "") : Qt.formatTime(new Date(e.start), Config.s.clock24 ? "HH:mm" : "h:mm AP")
    }
    function span(e) {
        if (e.allDay) return "all day"
        const f = Config.s.clock24 ? "HH:mm" : "h:mm AP"
        return Qt.formatTime(new Date(e.start), f) + " – " + Qt.formatTime(new Date(e.end), f)
    }

    // ---- reminder island ----
    property var reminded: ({})
    function remind() {
        // with Noctalia as the source its own reminders arrive as notifications, which the notification island shows
        const lead = Config.s.calRemindMin * 60000
        if (viaNoctalia || lead <= 0 || Desk.gameMode) return
        for (const e of events) {
            if (e.allDay || e.start <= now - 60000 || e.start - now > lead) continue
            const k = e.id + "|" + e.start
            if (reminded[k]) continue
            reminded[k] = true
            const sub = when(e) + (e.loc ? "  ·  " + e.loc : "")
            if (Desk.dnd) Island.splash("\uf133", e.title, sub, "dim", -1, 5000)
            else Island.flash("\uf133", e.title, sub)
        }
    }

    IpcHandler {
        target: "cal"
        function refresh(): void { root.refresh() }
        function state(): string { return JSON.stringify({ has: root.hasSource, n: root.events.length, err: root.error, next: root.next?.title ?? "" }) }
        function test(): void { root.noctaliaOk = true; const t = Date.now() + 5 * 60000; root.rawEvents = root.rawEvents.concat([{ id: "test", title: "Test event", start: t, end: t + 1800000, allDay: false, loc: "Zoom" }]); root.remind() }
    }
}
