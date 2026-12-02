pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Window switcher (Alt-Tab). The Hyprland bind (ALT+Tab / ALT+SHIFT+Tab) calls open(dir): the first press opens the
// panel on the next window in focus-history order, further presses step through. The panel commits on Alt release
// (or Enter), Esc cancels. Windows come from `hyprctl clients -j`, most recently used first.
Singleton {
    id: root
    property var wins: []                       // [{ address, cls, title, ws, monitor }]
    property int sel: 0
    readonly property bool open: Desk.pillState === "switcher"
    property int pendingDir: 1

    function open_(dir) {
        if (open) { step(dir); return }
        pendingDir = dir
        if (!load.running) load.running = true
    }
    function step(d) {
        if (wins.length === 0) return
        sel = (sel + d + wins.length) % wins.length
        idle.restart()
    }
    function commit() {
        const w = wins[sel]
        Desk.pillState = ""
        idle.stop()
        if (w) Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ window = 'address:" + w.address + "' })"])
    }
    function cancel() { Desk.pillState = ""; idle.stop() }
    Timer { id: idle; interval: 9000; onTriggered: root.cancel() }          // never leave it stuck open

    Process {
        id: load
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let c = []
                try { c = JSON.parse(text) } catch (e) { return }
                c = c.filter(x => x.mapped && !x.hidden && (x.workspace?.id ?? -1) >= 0)
                c.sort((a, b) => a.focusHistoryID - b.focusHistoryID)
                root.wins = c.map(x => ({ address: x.address, cls: x.class, title: x.title, ws: x.workspace.id, monitor: x.monitor }))
                if (root.wins.length === 0) return
                root.sel = root.pendingDir > 0 ? Math.min(1, root.wins.length - 1) : root.wins.length - 1
                Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
                Desk.pillState = "switcher"
                idle.restart()
            }
        }
    }

    IpcHandler {
        target: "switcher"
        function next(): void { root.open_(1) }
        function prev(): void { root.open_(-1) }
        function commit(): void { root.commit() }
        function cancel(): void { root.cancel() }
        function state(): string { return JSON.stringify({ open: root.open, sel: root.sel, wins: root.wins.map(w => w.cls + ": " + w.title.slice(0, 30)) }) }
    }
}
