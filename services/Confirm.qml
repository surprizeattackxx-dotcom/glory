pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Accept-or-revert (idea: Omarchy's plugin apply: Enter keeps, Escape reverts). A change is applied NOW; a panel counts
// down, and unless you press Enter (keep) the change is undone. Closing the panel any other way also undoes it, so an
// unattended or forgotten change never sticks.
//   Confirm.keep("Title", ["what changed", ...], () => apply(), () => undo(), 10)
Singleton {
    id: root
    property var req: null                        // { title, lines, seconds }
    property int left: 0
    readonly property bool active: req !== null
    property var _undo: null

    // ---- history: what changed and how to take it back. Kept changes stay undoable until GLORY restarts ----
    property var history: []                      // newest first: { at, title, lines, kept, undone, undo }
    function undoEntry(i) {
        const e = history[i]
        if (!e || !e.kept || e.undone || !e.undo) return false
        try { e.undo() } catch (x) { console.warn("confirm: undo failed", x); return false }
        const h = history.slice(); h[i] = Object.assign({}, e, { undone: true }); history = h; saveHistory()
        Island.splash("\uf0e2", "Undone", e.title, "dim", -1, 1800); return true
    }
    function saveHistory() { histFile.setText(JSON.stringify(history.map(e => ({ at: e.at, title: e.title, lines: e.lines, kept: e.kept, undone: e.undone })), null, 1)) }
    FileView { id: histFile; path: Quickshell.env("HOME") + "/.local/state/glory-changes.json" }

    function keep(title, lines, applyFn, undoFn, seconds) {
        if (active) decide(true)                  // a pending change is kept as it is when a new one arrives
        try { applyFn() } catch (e) { console.warn("confirm: apply failed", e); return }
        _undo = undoFn
        left = seconds ?? 10
        req = { title: title, lines: lines ?? [], seconds: left }
        Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
        Desk.pillState = "confirm"
        tick.restart()
    }
    function decide(yes, why) {
        if (!req) return
        console.info("confirm: decide", yes, why ?? "", "pill=" + Desk.pillState, "left=" + left)
        tick.stop()
        const u = _undo; _undo = null
        history = [{ at: Date.now(), title: req.title, lines: req.lines, kept: yes, undone: !yes, undo: yes ? u : null }].concat(history).slice(0, 30)
        saveHistory()
        req = null
        if (Desk.pillState === "confirm") Desk.pillState = ""
        if (!yes && u) { try { u() } catch (e) { console.warn("confirm: undo failed", e) } }
        Island.splash(yes ? "\uf00c" : "\uf0e2", yes ? "Kept" : "Reverted", "", yes ? "ok" : "dim", -1, 1800)
    }
    Timer { id: tick; interval: 1000; repeat: true; onTriggered: { root.left--; if (root.left <= 0) root.decide(false, "timeout") } }
    Connections { target: Desk; function onPillStateChanged() { if (root.active && Desk.pillState !== "confirm") root.decide(false, "pill moved to '" + Desk.pillState + "'") } }

    IpcHandler {
        target: "confirm"
        function yes(): void { root.decide(true) }
        function no(): void { root.decide(false) }
        function undo(i: int): bool { return root.undoEntry(i) }
        function history(): string { return JSON.stringify(root.history.map(e => ({ title: e.title, kept: e.kept, undone: e.undone }))) }
        function state(): string { return JSON.stringify({ active: root.active, left: root.left, title: root.req?.title ?? "" }) }
        // a config key with a revert window: confirm keep <key> <json> [seconds]  (scripts use this for risky switches)
        function setting(key: string, value: string, seconds: int): string {
            if (!(key in Config.s)) return "unknown key"
            let v; try { v = JSON.parse(value) } catch (e) { v = value }
            const old = Config.s[key]
            root.keep("Keep this setting?", [key + " → " + JSON.stringify(v)], () => { Config.s[key] = v }, () => { Config.s[key] = old }, seconds > 0 ? seconds : 10)
            return "applied, reverts in " + root.left + "s unless kept"
        }
    }
}
