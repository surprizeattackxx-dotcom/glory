pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Wallhaven browser for the picker: search, sort, page, download into ~/Pictures/wallpapers.
// Public API, SFW only, no key needed. https://wallhaven.cc/help/api
Singleton {
    id: root

    property string query: ""
    property string sorting: "toplist"         // toplist | hot | date_added | random | relevance
    property string category: "110"            // general / anime / people bits
    property bool uhd: true                     // at least 3840x2160
    property bool wide: false                   // ultrawide only (good for spanning)
    property var items: []                      // [{ id, thumb, full, res, ext, colors, local }]
    property int page: 0
    property int lastPage: 1
    property bool loading: false
    property string error: ""
    property var downloading: ({})              // id -> true
    signal downloaded(string id, string path)
    property var applyOnDone: ({})
    onDownloaded: (id, path) => { const t = applyOnDone[id]; if (t) { delete applyOnDone[id]; Wall.applyPath(path, t) } }

    readonly property string dir: Wall.dir
    function localPath(it) { return dir + "/wallhaven-" + it.id + "." + it.ext }

    function search(reset) {
        if (reset) { page = 0; items = []; lastPage = 1 }
        if (loading || page >= lastPage) return
        loading = true; error = ""
        const p = page + 1
        let url = "https://wallhaven.cc/api/v1/search?purity=100&categories=" + category + "&page=" + p
            + "&sorting=" + (query && sorting === "toplist" ? "relevance" : sorting)
        if (sorting === "toplist") url += "&topRange=1M"
        if (uhd) url += "&atleast=" + (wide ? "5120x1440" : "3840x2160")
        if (wide) url += "&ratios=32x9,21x9"
        if (query) url += "&q=" + encodeURIComponent(query)
        fetch.forPage = p
        fetch.command = ["curl", "-sfL", "--max-time", "15", url]
        fetch.running = true
    }
    function more() { search(false) }

    Process {
        id: fetch
        property int forPage: 1
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                try {
                    const j = JSON.parse(text)
                    const got = (j.data ?? []).map(d => ({
                        id: d.id, thumb: d.thumbs.large, full: d.path, res: d.resolution,
                        ext: (d.path.split(".").pop() || "jpg"), colors: d.colors ?? [], ratio: parseFloat(d.ratio) || 1.78
                    }))
                    root.items = fetch.forPage === 1 ? got : root.items.concat(got)
                    root.page = fetch.forPage
                    root.lastPage = j.meta?.last_page ?? root.page
                    if (!got.length && fetch.forPage === 1) root.error = "nothing found"
                } catch (e) { root.error = "wallhaven didn't answer" }
            }
        }
        onExited: code => { if (code !== 0) { root.loading = false; root.error = "wallhaven didn't answer" } }
    }

    // one download at a time per item; finished files land in the library
    function download(it) {
        if (!it || downloading[it.id]) return
        const d = Object.assign({}, downloading); d[it.id] = true; downloading = d
        const proc = dl.createObject(root, { item: it })
        proc.running = true
    }
    Component {
        id: dl
        Process {
            id: p
            property var item
            readonly property string out: root.localPath(item)
            command: ["sh", "-c", 'test -s "$2" || curl -sfL --max-time 120 -o "$2.part" "$1" && { test -s "$2" || mv "$2.part" "$2"; }', "sh", item.full, out]
            onExited: code => {
                const d = Object.assign({}, root.downloading); delete d[p.item.id]; root.downloading = d
                if (code === 0) root.downloaded(p.item.id, p.out)
                else root.error = "download failed"
                p.destroy()
            }
        }
    }

    IpcHandler {
        target: "wallhaven"
        function search(q: string): string { root.query = q; root.search(true); return "ok" }
        function count(): int { return root.items.length }
        // download result #n and put it on a target (all | DP-1 | span2 ...)
        function take(n: string, target: string): string {
            const it = root.items[parseInt(n)]
            if (!it) return "no item"
            root.applyOnDone[it.id] = target
            root.download(it)
            return it.id
        }
    }
}
