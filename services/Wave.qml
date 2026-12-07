pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Live spectrum of what is playing (scripts/wave.py), only while media plays.
Singleton {
    id: root
    readonly property int bars: 12
    property var levels: new Array(bars).fill(0)     // 0..1
    property bool wanted: false                       // set by whoever shows it
    readonly property bool running: proc.running

    // kick detection on the low bands: fires `kick(strength)` on bass hits
    signal kick(real strength)
    property real bassAvg: 0
    property real lastKick: 0
    property string lastLine: ""
    IpcHandler { target: "wave"; function kick(): void { root.kick(1) } }
    function detect() {
        const b = (levels[0] + levels[1] + levels[2]) / 3
        const now = Date.now()
        if (b > 0.42 && b > bassAvg * 1.35 + 0.06 && now - lastKick > 200) { lastKick = now; kick(Math.min(1, b)) }
        bassAvg = bassAvg * 0.9 + b * 0.1
    }

    Process {
        id: proc
        // the pill's wave, the wallpaper visualizer and the bass pulse all feed off this one capture
        running: (root.wanted || (Config.s.desktopWidgets && Config.s.dwViz) || Config.s.wallViz !== "off" || Config.s.wallPulse) && Media.playing && !Desk.gameMode
        command: [Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python",
                  Quickshell.shellPath("scripts/wave.py"), String(root.bars)]
        stdout: SplitParser {
            onRead: line => {
                if (line.length !== root.bars) return
                if (line === root.lastLine) return           // levels are 0-9 steps: most frames repeat, and re-assigning them wakes every binding that reads them
                root.lastLine = line
                const out = []
                for (let i = 0; i < line.length; i++) out.push(line.charCodeAt(i) - 48)
                root.levels = out.map(v => v / 9)
                root.detect()
            }
        }
        onRunningChanged: if (!running) { root.lastLine = ""; root.levels = new Array(root.bars).fill(0) }
    }
}
