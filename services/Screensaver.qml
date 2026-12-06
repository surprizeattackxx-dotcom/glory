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

    IdleMonitor {
        enabled: root.enabled && !root.active && !Lock.locked && !Desk.gameMode
        timeout: Math.max(30, Config.s.screensaverMin * 60)
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) root.start()
    }
    Connections { target: Lock; function onLockedChanged() { if (Lock.locked) root.stop() } }

    IpcHandler {
        target: "screensaver"
        function start(): void { root.start() }
        function stop(): void { root.stop() }
        function state(): string { return JSON.stringify({ active: root.active, minutes: Config.s.screensaverMin }) }
    }
}
