pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// System health & updates: checks pacman/flatpak updates and failed user systemd units.
Singleton {
    id: root

    property int pacmanUpdates: 0
    property int flatpakUpdates: 0
    property int failedUnits: 0
    property string failedNames: ""
    property bool checking: false

    readonly property int totalUpdates: pacmanUpdates + flatpakUpdates
    readonly property bool hasAlert: totalUpdates > 0 || failedUnits > 0

    Process {
        id: probeP
        command: ["python3", Quickshell.shellPath("scripts/sysprobe.py"), "health"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.checking = false
                try {
                    const j = JSON.parse(text)
                    root.pacmanUpdates = j.pacman ?? 0
                    root.flatpakUpdates = j.flatpak ?? 0
                    root.failedUnits = j.failed ?? 0
                    root.failedNames = j.failedNames ?? ""
                } catch (e) {}
            }
        }
        onExited: root.checking = false
    }

    Timer {
        interval: 15000
        running: Config.s.showUpdates
        onTriggered: root.refresh()
    }
    Timer {
        interval: 3 * 3600 * 1000
        running: Config.s.showUpdates
        repeat: true
        onTriggered: root.refresh()
    }

    function refresh() {
        if (probeP.running) return
        checking = true
        probeP.running = true
    }

    function upgrade() {
        const cmd = flatpakUpdates > 0
            ? "sudo pacman -Syu && flatpak update; echo; read -p 'press enter' x"
            : "sudo pacman -Syu; echo; read -p 'press enter' x"
        Quickshell.execDetached([Config.s.terminal || "kitty", "sh", "-c", cmd])
    }

    IpcHandler {
        target: "syshealth"
        function refresh(): void { root.refresh() }
        function upgrade(): void { root.upgrade() }
        function state(): string {
            return JSON.stringify({
                pacman: root.pacmanUpdates, flatpak: root.flatpakUpdates,
                total: root.totalUpdates, failed: root.failedUnits,
                failedNames: root.failedNames, checking: root.checking
            })
        }
    }
}
