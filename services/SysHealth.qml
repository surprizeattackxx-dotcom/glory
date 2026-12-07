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
        const cmd = [
            "if command -v paru >/dev/null 2>&1; then paru -Syu;",
            "elif command -v yay >/dev/null 2>&1; then yay -Syu;",
            "else sudo pacman -Syu; fi;",
            "if command -v flatpak >/dev/null 2>&1; then echo; flatpak update; fi;",
            "if systemctl --user --failed --no-legend --plain | grep -q .; then",
            "  echo; echo '--- Failed user systemd units ---';",
            "  systemctl --user --failed --no-pager;",
            "  printf '\\nClear failed units? [y/N] '; read -r ans;",
            "  case \"$ans\" in [yY]*) systemctl --user reset-failed && echo 'Cleared.' ;; esac;",
            "fi;",
            "qs -c glory ipc call syshealth refresh >/dev/null 2>&1 || true;",
            "echo; printf 'Done — press enter to close... '; read -r _"
        ].join(" ")
        Desk.launch([Config.s.terminal || "kitty", "sh", "-c", cmd])
    }

    function inspectFailed() {
        const cmd = [
            "echo '--- Failed user systemd units ---';",
            "systemctl --user --failed --no-pager;",
            "echo; printf 'Clear failed units? [y/N] '; read -r ans;",
            "case \"$ans\" in [yY]*) systemctl --user reset-failed && echo 'Cleared.' ;; esac;",
            "qs -c glory ipc call syshealth refresh >/dev/null 2>&1 || true;",
            "echo; printf 'Press enter to close... '; read -r _"
        ].join(" ")
        Desk.launch([Config.s.terminal || "kitty", "sh", "-c", cmd])
    }

    IpcHandler {
        target: "syshealth"
        function refresh(): void { root.refresh() }
        function upgrade(): void { root.upgrade() }
        function inspectFailed(): void { root.inspectFailed() }
        function state(): string {
            return JSON.stringify({
                pacman: root.pacmanUpdates, flatpak: root.flatpakUpdates,
                total: root.totalUpdates, failed: root.failedUnits,
                failedNames: root.failedNames, checking: root.checking
            })
        }
    }
}
