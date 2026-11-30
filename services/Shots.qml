pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Screenshot island. Noctalia's screenshots land in the clipboard only (no file, no toast), so this
// watches the clipboard for images, keeps a cached copy and offers Save / Annotate / Open on the pill.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("HOME") + "/.cache/glory/shots"
    readonly property string saveDir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    property var current: null            // { path, t }
    property bool hold: false
    property bool ready: false
    Timer { running: true; interval: 2500; onTriggered: root.ready = true }      // the clipboard's old image isn't news

    function show(path) { current = { path: path, t: Date.now() }; life.restart() }
    function dismiss() { life.stop(); current = null; hold = false }
    Timer { id: life; interval: 8000; onTriggered: if (root.hold) restart(); else root.current = null }

    function save() {
        if (!current) return
        const f = saveDir + "/Screenshot-" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") + ".png"
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && cp "$2" "$3"', "sh", saveDir, current.path, f])
        dismiss()
        Island.splash("\uf0c7", "Saved", f.replace(Quickshell.env("HOME"), "~"), "ok", -1, 2800)
    }
    function annotate() { if (current) Quickshell.execDetached(["noctalia", "msg", "annotate", current.path]); dismiss() }
    function open() { if (current) Quickshell.execDetached(["xdg-open", current.path]); dismiss() }

    Process {
        running: Config.s.shotIsland
        command: ["wl-paste", "--type", "image/png", "--watch", "sh", "-c",
                  'f="' + root.dir + '/$(date +%s%N).png"; mkdir -p "' + root.dir + '"; cat > "$f"; if [ -s "$f" ]; then echo "$f"; else rm -f "$f"; fi']
        stdout: SplitParser {
            onRead: line => {
                const f = line.trim()
                if (!f.startsWith("/")) return
                if (!root.ready || !Config.s.shotIsland || Desk.gameMode) { Quickshell.execDetached(["rm", "-f", f]); return }
                root.show(f)
            }
        }
    }
    // keep the cache small: nothing older than a day
    Timer { running: true; interval: 3600000; triggeredOnStart: true
        onTriggered: Quickshell.execDetached(["find", root.dir, "-name", "*.png", "-mmin", "+1440", "-delete"]) }

    IpcHandler {
        target: "shots"
        function test(path: string): void { root.show(path) }
        function save(): void { root.save() }
        function state(): string { return JSON.stringify({ cur: root.current?.path ?? "" }) }
    }
}
