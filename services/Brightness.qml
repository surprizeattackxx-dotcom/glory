pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Monitor brightness via ddcutil (DP-1 / external display VCP 10).
// Writes are debounced so scrolling or dragging sliders never floods I2C.
Singleton {
    id: root

    property real value: 1.0        // 0..1
    property bool available: false
    readonly property int pct: Math.round(value * 100)
    signal bumped(real v)

    property int _pendingPct: -1

    Process {
        id: readP
        running: true
        command: ["ddcutil", "--display", String(Config.s.ddcDisplay), "getvcp", "10", "--brief"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Output format: "VCP 10 C <cur> <max>"
                const m = text.match(/VCP\s+10\s+\S+\s+(\d+)\s+(\d+)/)
                if (!m) return
                const cur = parseInt(m[1]), max = Math.max(1, parseInt(m[2]))
                root.value = Math.max(0, Math.min(1, cur / max))
                root.available = true
            }
        }
    }

    Process {
        id: writeP
        property int pctArg: 100
        command: ["ddcutil", "--display", String(Config.s.ddcDisplay), "setvcp", "10", String(pctArg)]
        onExited: code => {
            if (code === 0) root.available = true
            if (root._pendingPct >= 0) {
                const next = root._pendingPct
                root._pendingPct = -1
                _runWrite(next)
            }
        }
    }

    Timer {
        id: debounce
        interval: 120
        onTriggered: {
            if (root._pendingPct < 0) return
            const next = root._pendingPct
            root._pendingPct = -1
            if (!writeP.running) _runWrite(next)
            else root._pendingPct = next
        }
    }

    function _runWrite(p) {
        writeP.pctArg = Math.max(0, Math.min(100, Math.round(p)))
        writeP.running = true
    }

    function refresh() {
        if (!readP.running) readP.running = true
    }

    function set(v) {
        const clamped = Math.max(0, Math.min(1, v))
        value = clamped
        _pendingPct = Math.round(clamped * 100)
        debounce.restart()
    }

    function step(delta) {
        set(value + delta)
        bumped(value)
    }

    IpcHandler {
        target: "brightness"
        function get(): real { return root.value }
        function set(v: real): void { root.set(v); root.bumped(root.value) }
        function up(): void { root.step(0.05) }
        function down(): void { root.step(-0.05) }
        function refresh(): void { root.refresh() }
        function state(): string { return JSON.stringify({ value: root.value, pct: root.pct, available: root.available, display: Config.s.ddcDisplay }) }
    }
}
