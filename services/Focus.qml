pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Focus mode: one switch for "leave me alone for N minutes".
//   - Silent (Noctalia's Do Not Disturb) on, put back how it was afterwards
//   - break nags paused
//   - the screens you're not on dim (modules/focus/FocusDim.qml)
//   - the countdown is a normal pill timer labelled Focus, so it pauses / cancels like any other
Singleton {
    id: root
    property bool active: false
    property int timerId: -1
    property bool prevDnd: false
    property real minutes: 0

    readonly property var item: Timers.items.find(i => i.id === timerId) ?? null
    // the timer vanished: it ran out (Timers calls done() first) or you cancelled it on the pill
    onItemChanged: if (active && !item) stop(false)

    function start(min) {
        const m = Math.max(1, Math.round(min ?? Config.s.focusMin))
        if (active) stop(true)
        prevDnd = Desk.dnd
        if (!Desk.dnd) Desk.setDnd(true)
        Timers.startTimer(m * 60000, "Focus", true)
        timerId = Timers.seq
        minutes = m
        active = true
        Island.splash("\uf06e", "Focus on", m + " min  ·  silent, screens dimmed", "ok", -1, 3200)
    }
    function stop(quiet) {
        if (!active) return
        active = false
        if (timerId >= 0) Timers.cancel(timerId)
        timerId = -1
        if (!prevDnd) Desk.setDnd(false)
        if (quiet !== true) Island.splash("\uf00c", "Focus off", "", "dim", -1, 2200)
    }
    function toggle() { active ? stop() : start() }
    // the timer ran out on its own
    function done() {
        Island.flash("\uf06e", "Focus done", Math.round(minutes) + " min  ·  nice work")
        if (Config.s.timerSound && !prevDnd) Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/complete.oga"])
        const m = minutes; active = false; timerId = -1
        if (!prevDnd) Desk.setDnd(false)
    }

    IpcHandler {
        target: "focus"
        function start(min: int): void { root.start(min > 0 ? min : Config.s.focusMin) }
        function stop(): void { root.stop() }
        function toggle(): void { root.toggle() }
        function state(): string { return JSON.stringify({ active: root.active, left: root.item ? Timers.text(root.item) : "" }) }
    }
}
