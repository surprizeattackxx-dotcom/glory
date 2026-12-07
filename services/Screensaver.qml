pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// Screensaver after idle (idea: Omarchy's idle screensaver). Starts when nothing has been touched for Config.s.screensaverMin minutes AND nothing
// holds the screen awake (video, a call, caffeine, a game). Any key or mouse move ends it; locking ends it too.
Singleton {
    id: root
    property bool active: false
    readonly property bool enabled: Config.s.screensaverMin > 0
    function start() { if (!Lock.locked) active = true }
    function stop() { active = false }

    // A video in a browser doesn't always hold a Wayland idle inhibitor (windowed, or a site that never asks for a wake lock), so on top of the
    // inhibitors we ask PipeWire whether anything is actually playing sound right now. While idle we re-check every 20 s, so a video that
    // starts later still keeps it away, and one that ends lets it start.
    property bool idleNow: false
    property string whyNot: ""
    IdleMonitor {
        enabled: root.enabled && !root.active && !Lock.locked && !Desk.gameMode
        timeout: Math.max(30, Config.s.screensaverMin * 60)
        respectInhibitors: true
        onIsIdleChanged: { root.idleNow = isIdle; if (isIdle) root.check() }
    }
    Timer { interval: 20000; repeat: true; running: root.idleNow && root.enabled && !root.active && !Lock.locked; onTriggered: root.check() }
    function check() {
        if (!Config.s.screensaverSkipAudio) { start(); return }
        if (!probe.running) probe.running = true
    }
    Process {
        id: probe
        command: ["sh", "-c", "pactl --format=json list sink-inputs 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                let playing = ""
                try {
                    for (const s of JSON.parse(text)) {
                        const p = s.properties ?? ({})
                        if (s.corked || s.mute || p["application.process.binary"] === "sd_dummy") continue
                        playing = p["application.name"] ?? "audio"; break
                    }
                } catch (e) {}                      // can't tell: behave as before and start
                root.whyNot = playing
                if (!playing && root.idleNow) root.start()
            }
        }
    }
    Connections { target: Lock; function onLockedChanged() { if (Lock.locked) root.stop() } }

    IpcHandler {
        target: "screensaver"
        function start(): void { root.start() }
        function stop(): void { root.stop() }
        function state(): string { return JSON.stringify({ active: root.active, minutes: Config.s.screensaverMin, idle: root.idleNow, blockedBy: root.whyNot }) }
        function idle(on: bool): void { root.idleNow = on; if (on) root.check() }          // test hook: pretend the idle timeout just fired
    }
}
