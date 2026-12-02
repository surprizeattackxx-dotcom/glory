pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Night light: warms every screen (tools/glory-gamma, wlr-gamma-control). On by hand (tile / key / IPC) or on a schedule
// (Settings: from / to, temperature). The helper fades in and out and restores the screen by itself when it ends.
Singleton {
    id: root
    property bool forced: false
    property int tick: 0
    readonly property string bin: Quickshell.env("HOME") + "/.local/share/glory/bin/glory-gamma"

    function minutes(hhmm) { const p = String(hhmm ?? "").split(":"); return (parseInt(p[0]) || 0) * 60 + (parseInt(p[1]) || 0) }
    readonly property bool scheduled: {
        tick
        if (!Config.s.nightAuto) return false
        const n = new Date(), m = n.getHours() * 60 + n.getMinutes(), a = minutes(Config.s.nightFrom), b = minutes(Config.s.nightTo)
        return a === b ? false : (a < b ? (m >= a && m < b) : (m >= a || m < b))
    }
    readonly property bool active: forced || scheduled
    Timer { interval: 30000; running: Config.s.nightAuto; repeat: true; onTriggered: root.tick++ }

    function toggle() {
        forced = !forced
        Island.splash("\uf186", forced ? "Night light on" : (scheduled ? "Night light: schedule" : "Night light off"), forced ? Config.s.nightK + " K" : "", forced ? "ok" : "dim", -1, 2200)
    }

    Process {
        id: helper
        command: [root.bin, String(Config.s.nightK)]
        running: root.active && !root.cycling
        stderr: SplitParser { onRead: line => console.warn("night light:", line) }
    }
    // a new temperature takes effect on the next start: stop, then start again (cycling keeps the binding intact)
    property bool cycling: false
    Connections {
        target: Config.s
        function onNightKChanged() { if (root.active) { root.cycling = true; again.restart() } }
    }
    Timer { id: again; interval: 1600; onTriggered: root.cycling = false }

    IpcHandler {
        target: "nightlight"
        function toggle(): void { root.toggle() }
        function set(on: bool): void { root.forced = on }
        function state(): string { return JSON.stringify({ active: root.active, forced: root.forced, scheduled: root.scheduled, k: Config.s.nightK }) }
    }
}
