pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Caffeine: hold the screen awake (the idle-inhibit protocol, same one Noctalia's caffeine and video players use).
// The inhibitor itself lives in a window (PillShell); this is the switch and its persistence for the session.
Singleton {
    id: root
    property bool on: false
    function toggle() { on = !on; Island.splash("\uf0f4", on ? "Caffeine on" : "Caffeine off", on ? "the screen stays awake" : "normal sleep rules", on ? "ok" : "dim", -1, 2200) }

    IpcHandler {
        target: "caffeine"
        function toggle(): void { root.toggle() }
        function set(on: bool): void { root.on = on }
        function state(): string { return JSON.stringify({ on: root.on }) }
    }
}
