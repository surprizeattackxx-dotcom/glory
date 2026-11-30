pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

// Break reminders (idea: DMS Wellbeing). Counts time you've actually been at the desk
// (Wayland idle-notify: 3 min without input = a break, which resets the count).
// After Config.s.breakMin minutes the pill nudges you, then again every 15 min until you take one.
// Never while gaming or watching something fullscreen.
Singleton {
    id: root
    property real activeMin: 0
    property real sinceNudge: 0
    readonly property bool quiet: Focus.active || Desk.gameMode || (Hyprland.focusedWorkspace?.hasFullscreen ?? false)

    IdleMonitor {
        id: idle
        enabled: Config.s.breakMin > 0
        timeout: 180
        respectInhibitors: true       // a playing video holds an inhibitor: that's not a break
        onIsIdleChanged: if (isIdle) { root.activeMin = 0; root.sinceNudge = 0 }
    }

    Timer {
        interval: 60000; repeat: true
        running: Config.s.breakMin > 0
        onTriggered: {
            if (idle.isIdle) return
            root.activeMin += 1
            if (root.sinceNudge > 0) root.sinceNudge += 1
            if (root.activeMin >= Config.s.breakMin && (root.sinceNudge === 0 || root.sinceNudge >= 15) && !root.quiet)
                root.nudge()
        }
    }

    readonly property var tips: ["Look at something 20 ft away for 20 s", "Stand up and stretch", "Grab some water", "Roll your shoulders, unclench your jaw"]
    function nudge() {
        sinceNudge = 1
        const h = Math.floor(activeMin / 60), m = Math.round(activeMin % 60)
        Island.splash("\uf0f4", "Take a break", (h ? h + "h " : "") + (m ? m + "m" : "") + " straight  ·  " + tips[Math.floor(Math.random() * tips.length)], "ok", -1, 9000)
    }

    IpcHandler {
        target: "breaks"
        function nudge(): void { root.nudge() }
        function status(): string { return JSON.stringify({ activeMin: root.activeMin, idle: idle.isIdle, quiet: root.quiet, every: Config.s.breakMin }) }
    }
}
