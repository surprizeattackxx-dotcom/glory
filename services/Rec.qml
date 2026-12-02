pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Screen recorder (idea: ActivSpot's recording indicator). scripts/rec.py does the recording (GPU Screen Recorder through the
// portal, one monitor, region cut out on stop); this is the state for the pill: a red chip with a timer, a notice when saved.
Singleton {
    id: root
    property string state: "idle"               // idle | selecting | recording | finishing
    property real startedAt: 0
    property int secs: 0
    readonly property bool busy: state !== "idle"
    readonly property string monitor: Config.s.recMonitor
    property string lastFile: ""

    function clock(s) { const m = Math.floor(s / 60), r = s % 60; return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r }
    function start(mode) { if (busy) return; state = "selecting"; p.mode = mode; p.running = true }
    function stop() { if (state === "recording" || state === "selecting") Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/rec.py"), "stop"]) }
    function toggle(mode) { busy ? stop() : start(mode ?? "region") }
    function reveal() { if (lastFile) Quickshell.execDetached(["xdg-open", lastFile.replace(/\/[^/]*$/, "")]) }

    Process {
        id: p
        property string mode: "region"
        command: ["python3", Quickshell.shellPath("scripts/rec.py"), "start", root.monitor, mode]
        stdout: SplitParser {
            onRead: line => {
                const l = line.trim()
                if (l === "selecting") root.state = "selecting"
                else if (l === "recording") { root.state = "recording"; root.startedAt = Date.now(); root.secs = 0 }
                else if (l === "finishing") root.state = "finishing"
                else if (l === "cancelled") root.state = "idle"
                else if (l.startsWith("saved ")) {
                    root.lastFile = l.slice(6); root.state = "idle"
                    Island.splash("\uf03d", "Recording saved", root.lastFile.replace(Quickshell.env("HOME"), "~"), "ok", -1, 4200)
                } else if (l.startsWith("error ")) {
                    root.state = "idle"
                    Island.splash("\uf03d", "Recording failed", l.slice(6), "dim", -1, 5000)
                }
            }
        }
        onExited: if (root.state !== "idle") root.state = "idle"
    }
    Timer { running: root.state === "recording"; interval: 500; repeat: true; onTriggered: root.secs = Math.floor((Date.now() - root.startedAt) / 1000) }

    IpcHandler {
        target: "rec"
        function toggle(mode: string): void { root.toggle(mode || "region") }
        function stop(): void { root.stop() }
        function state(): string { return JSON.stringify({ state: root.state, secs: root.secs, monitor: root.monitor, last: root.lastFile }) }
    }
}
