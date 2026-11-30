pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Wallpaper housekeeping that isn't a transition:
//  - colour index of the library (scripts/wallcolors.py) for the picker's colour filter
//  - auto-rotate: a random library wallpaper every N minutes (Config.s.rotateMin)
//  - daily Wallhaven: first unlock/boot of the day pulls one fresh top pick
Singleton {
    id: root

    // ---- colour index ----
    readonly property string colorFile: Quickshell.env("HOME") + "/.cache/glory/wallcolors.json"
    property var colors: ({})          // path -> { hex, bucket }
    readonly property var buckets: ["red", "orange", "yellow", "green", "cyan", "blue", "purple", "pink", "light", "dark"]
    readonly property var swatch: ({ red: "#e5484d", orange: "#f76b15", yellow: "#ffc53d", green: "#46a758", cyan: "#00a2c7",
                                     blue: "#3e63dd", purple: "#8e4ec6", pink: "#d6409f", light: "#eeeeee", dark: "#2a2a30" })
    function bucketOf(path) { return colors[path]?.bucket ?? "" }
    function thumbOf(path) { const t = colors[path]?.thumb; return t ? "file://" + t : "" }
    function fieldOf(path) { const f = colors[path]?.field; return f ? "file://" + f : "" }
    function resOf(path) { return colors[path]?.res ?? "" }
    function hexOf(path) { return colors[path]?.hex ?? "#222" }

    // ---- favourites + recent (picker tabs) ----
    readonly property string listFile: Quickshell.env("HOME") + "/.local/state/glory-wall-lists.json"
    property var favs: []
    property var recent: []
    FileView {
        id: lists
        path: root.listFile
        printErrors: false
        onLoaded: { try { const j = JSON.parse(text()); root.favs = j.favs ?? []; root.recent = j.recent ?? [] } catch (e) {} }
    }
    function saveLists() { lists.setText(JSON.stringify({ favs: favs, recent: recent })) }
    function isFav(path) { return favs.indexOf(path) >= 0 }
    function toggleFav(path) {
        if (!path) return
        favs = isFav(path) ? favs.filter(p => p !== path) : [path].concat(favs)
        saveLists()
    }
    Connections {
        target: Wall
        function onCurrentChanged() {
            const p = Wall.current.kind === "image" ? Wall.current.path : ""
            if (!p || root.recent[0] === p) return
            root.recent = [p].concat(root.recent.filter(x => x !== p)).slice(0, 24)
            root.saveLists()
        }
    }
    FileView {
        path: root.colorFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.colors = JSON.parse(text()) } catch (e) {} }
    }
    Process { id: index; command: [Wall.outlinePy, Quickshell.shellPath("scripts/wallcolors.py"), Wall.dir] }
    function reindex() { if (!index.running && !Desk.gameMode) index.running = true }
    // new files show up (Wallhaven downloads, drops) → index them a bit later
    Connections { target: Wall; function onFilesChanged() { reidx.restart() } }
    Timer { id: reidx; interval: 4000; onTriggered: root.reindex() }
    Timer { interval: 8000; running: true; onTriggered: root.reindex() }

    // ---- auto-rotate ----
    function randomPick() {
        const imgs = Wall.files
        if (!imgs.length) return
        const cur = Wall.current.path
        let p = cur
        for (let i = 0; i < 6 && p === cur; i++) p = imgs[Math.floor(Math.random() * imgs.length)].path
        Wall.applyPath(p, "all")
    }
    Timer {
        interval: Math.max(1, Config.s.rotateMin) * 60000
        running: Config.s.rotateMin > 0 && !Desk.gameMode
        repeat: true
        onTriggered: root.randomPick()
    }

    // ---- daily Wallhaven pick ----
    readonly property string dayFile: Quickshell.env("HOME") + "/.local/state/glory-daily-wallhaven"
    property string lastDay: ""
    FileView { id: dayStore; path: root.dayFile; onLoaded: root.lastDay = text().trim(); printErrors: false }
    function today() { return Qt.formatDate(new Date(), "yyyy-MM-dd") }
    function daily(force) {
        if (!force && (!Config.s.dailyWallhaven || lastDay === today())) return
        lastDay = today()
        dayStore.setText(lastDay)
        fetch.running = false
        // toplist of the last day, 4K+, anime + general, one at random from the first page
        fetch.command = ["curl", "-sfL", "--max-time", "15",
                         "https://wallhaven.cc/api/v1/search?sorting=toplist&topRange=1d&categories=110&purity=100&atleast=3840x2160&ratios=16x9"]
        fetch.running = true
    }
    Process {
        id: fetch
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text).data ?? []
                    if (!d.length) return
                    const it = d[Math.floor(Math.random() * Math.min(8, d.length))]
                    const ext = it.path.split(".").pop() || "jpg"
                    const out = Wall.dir + "/wallhaven-" + it.id + "." + ext
                    get.out = out
                    get.command = ["sh", "-c", 'test -s "$2" || { curl -sfL --max-time 120 -o "$2.part" "$1" && mv "$2.part" "$2"; }', "sh", it.path, out]
                    get.running = true
                } catch (e) {}
            }
        }
    }
    Process {
        id: get
        property string out
        onExited: code => { if (code === 0) Wall.applyPath(get.out, "all") }
    }
    // check at start and every half hour (catches the first wake of the day)
    Timer { interval: 30 * 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: Qt.callLater(() => root.daily(false)) }

    IpcHandler {
        target: "wallmore"
        function rotate(): string { root.randomPick(); return Wall.current.path }
        function daily(): string { root.daily(true); return "fetching" }
        function reindex(): string { root.reindex(); return "ok" }
        function color(path: string): string { return root.bucketOf(path) }
        function count(bucket: string): int { return Object.values(root.colors).filter(c => c.bucket === bucket).length }
    }
}
