pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What you open, remembered: Spotlight floats frequently / recently used apps to the top.
// score = launches decayed with a 14 day half-life; boost = a capped log of it.
Singleton {
    id: root
    readonly property string path: Quickshell.env("HOME") + "/.local/state/glory-frecency.json"
    property var data: ({})                 // { id: { n, t } }
    readonly property real halfLife: 14 * 86400000

    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: { try { root.data = JSON.parse(text()) } catch (e) {} }
        onLoadFailed: Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/state"])
    }
    function score(id) {
        const e = data[id]
        return e ? e.n * Math.pow(0.5, (Date.now() - e.t) / halfLife) : 0
    }
    // added to a match score (0..~35)
    function boost(id) { const s = score(id); return s > 0 ? Math.min(35, 12 * Math.log2(1 + s)) : 0 }
    function bump(id) {
        if (!id) return
        const d = Object.assign({}, data)
        d[id] = { n: score(id) + 1, t: Date.now() }          // fold the decay in so n stays the live score
        // keep the file small: drop what has faded to nothing
        for (const k of Object.keys(d)) if (k !== id && d[k].n * Math.pow(0.5, (Date.now() - d[k].t) / halfLife) < 0.05) delete d[k]
        data = d
        file.setText(JSON.stringify(d))
    }
    function forget() { data = ({}); file.setText("{}") }

    IpcHandler {
        target: "frecency"
        function bump(id: string): void { root.bump(id) }
        function forget(): void { root.forget() }
        function top(): string { return Object.keys(root.data).sort((a, b) => root.score(b) - root.score(a)).slice(0, 8).map(k => k + " " + root.score(k).toFixed(1)).join("\n") }
    }
}
