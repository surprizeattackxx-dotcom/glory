pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Caps Lock state from the keyboard LEDs (/sys/class/leds/*::capslock). Hyprland has no event for it, and sysfs doesn't notify,
// so a 250 ms timer re-reads the (tiny) files. Shows a pill splash when it changes (a splash, not the volume OSD: that one is hidden when the OSD style is "dial"); never at startup.
Singleton {
    id: root
    property bool caps: false
    property bool ready: false
    property bool now: false

    // One shell loop prints the LED values every 250 ms. When the shell exits its stdout closes, the next echo gets SIGPIPE and the loop ends by itself.
    Process {
        running: true
        command: ["sh", "-c", "while :; do for f in /sys/class/leds/*::capslock/brightness; do [ -r \"$f\" ] && printf '%s' \"$(cat \"$f\")\"; done; echo || exit 0; sleep 0.25; done"]
        stdout: SplitParser { onRead: line => root.now = /[1-9]/.test(line) }
    }
    onNowChanged: {
        if (!ready) return
        set(now)
    }
    function set(on) {
        if (on === caps) return
        caps = on
        if (Config.s.capsOsd) Island.splash(on ? "\uf023" : "\uf09c", "Caps Lock", on ? "On" : "Off", on ? "warn" : "dim", -1, 1600)
    }
    Timer { interval: 1500; running: true; onTriggered: { root.caps = root.now; root.ready = true } }

    IpcHandler {
        target: "capsstate"
        function state(): string { return JSON.stringify({ caps: root.caps, now: root.now }) }
        function fake(on: bool): void { root.set(on) }          // test hook: show the OSD without touching the keyboard
    }
}
