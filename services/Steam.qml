pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Steam downloads for the pill (idea: a download island). scripts/steamdl.py watches Steam's appmanifest files and streams
// what is downloading; this turns it into a chip with progress + speed, and a splash when a game starts / finishes.
Singleton {
    id: root
    property var items: []                      // [{ appid, name, phase, got, total, speed, eta }]
    readonly property var top: items.length > 0 ? items[0] : null
    readonly property real frac: top && top.total > 0 ? Math.min(1, top.got / top.total) : 0
    readonly property bool active: items.length > 0 && Config.s.dlIsland
    property bool ready: false
    Timer { running: true; interval: 4000; onTriggered: root.ready = true }      // a download already running at start isn't news

    function bytes(n) {
        if (n >= 1e9) return (n / 1e9).toFixed(n >= 1e10 ? 0 : 1) + " GB"
        if (n >= 1e6) return (n / 1e6).toFixed(n >= 1e8 ? 0 : 1) + " MB"
        return Math.round(n / 1e3) + " KB"
    }
    function rate(n) { return n > 0 ? bytes(n) + "/s" : "…" }
    function eta(s) {
        if (s < 0) return ""
        if (s < 90) return s + "s left"
        if (s < 5400) return Math.round(s / 60) + " min left"
        return (s / 3600).toFixed(1) + " h left"
    }
    function open() { Quickshell.execDetached(["xdg-open", "steam://open/downloads"]) }

    Process {
        running: Config.s.dlIsland
        command: ["python3", Quickshell.shellPath("scripts/steamdl.py")]
        stdout: SplitParser {
            onRead: line => {
                let d
                try { d = JSON.parse(line) } catch (e) { return }
                if (JSON.stringify(d.items) !== JSON.stringify(root.items)) root.items = d.items
                if (!root.ready || Desk.gameMode) return
                for (const n of d.started) Island.splash("\uf019", "Downloading", n, "dim", -1, 2600, () => root.open())
                for (const n of d.done) Island.splash("\uf00c", "Ready to play", n, "ok", 1, 4200, () => root.open())
            }
        }
    }

    IpcHandler {
        target: "steam"
        function state(): string { return JSON.stringify({ active: root.active, items: root.items }) }
    }
}
