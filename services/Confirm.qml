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
