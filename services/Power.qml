pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Power profile switcher: reads powerprofilesctl if available, else Linux CPU EPP sysfs.
// Supports "performance" | "balanced" | "power-saver".
Singleton {
    id: root

    property string profile: "balanced"
    property string backend: "epp"      // powerprofilesctl | epp
    property bool busy: false

    readonly property string label: profile === "performance" ? "Perf" : profile === "power-saver" ? "Saver" : "Balanced"

    function _norm(raw) {
        const s = (raw || "").trim().toLowerCase()
        if (s === "performance") return "performance"
        if (s === "power" || s === "power-saver" || s === "balance_power") return "power-saver"
        return "balanced"
    }

    function _eppVal(prof) {
        if (prof === "performance") return "performance"
        if (prof === "power-saver") return "power"
        return "balance_performance"
    }

    Process {
        id: pollP
        running: true
        command: ["sh", "-c",
            "if command -v powerprofilesctl >/dev/null 2>&1; then " +
            "  echo \"ppctl:$(powerprofilesctl get 2>/dev/null)\"; " +
            "elif [ -r /sys/devices/system/cpu/cpufreq/policy0/energy_performance_preference ]; then " +
            "  echo \"epp:$(cat /sys/devices/system/cpu/cpufreq/policy0/energy_performance_preference 2>/dev/null)\"; " +
            "fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (!t) return
                const idx = t.indexOf(":")
                root.backend = t.slice(0, idx)
                root.profile = root._norm(t.slice(idx + 1))
            }
        }
    }

    Process {
        id: setP
        property string target: "balanced"
        command: ["sh", "-c",
            "if command -v powerprofilesctl >/dev/null 2>&1; then " +
            "  powerprofilesctl set \"$1\"; " +
            "else " +
            "  v=\"$2\"; " +
            "  if [ -w /sys/devices/system/cpu/cpufreq/policy0/energy_performance_preference ]; then " +
            "    for f in /sys/devices/system/cpu/cpufreq/policy*/energy_performance_preference; do printf '%s' \"$v\" > \"$f\"; done; " +
            "  else " +
            "    pkexec sh -c 'for f in /sys/devices/system/cpu/cpufreq/policy*/energy_performance_preference; do printf \"%s\" \"$1\" > \"$f\"; done' sh \"$v\"; " +
            "  fi; " +
            "fi",
            "sh", setP.target, root._eppVal(setP.target)
        ]
        onExited: code => {
            root.busy = false
            if (code === 0) {
                root.profile = setP.target
                Island.splash("\uf0e7", "Power profile", root.label, "ok", -1, 2000)
            }
            pollP.running = true
        }
    }

    Timer { interval: 30000; running: true; repeat: true; onTriggered: if (!pollP.running && !setP.running) pollP.running = true }

    function set(prof) {
        if (setP.running) return
        const p = _norm(prof)
        busy = true
        setP.target = p
        setP.running = true
    }

    function cycle() {
        const order = ["balanced", "performance", "power-saver"]
        const next = order[(order.indexOf(profile) + 1) % order.length]
        set(next)
    }

    IpcHandler {
        target: "power"
        function set(prof: string): void { root.set(prof) }
        function cycle(): void { root.cycle() }
        function state(): string { return JSON.stringify({ profile: root.profile, label: root.label, backend: root.backend, busy: root.busy }) }
    }
}
