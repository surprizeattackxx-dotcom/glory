pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Live spectrum of what is playing (scripts/wave.py), only while media plays.
Singleton {
    id: root
    readonly property int bars: 12
    property var levels: new Array(bars).fill(0)     // 0..1
    property bool wanted: false                       // set by whoever shows it
    readonly property bool running: proc.running

    Process {
        id: proc
        running: root.wanted && Media.playing
        command: [Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python",
                  Quickshell.shellPath("scripts/wave.py"), String(root.bars)]
        stdout: SplitParser {
            onRead: line => {
                if (line.length !== root.bars) return
                const out = []
                for (let i = 0; i < line.length; i++) out.push(line.charCodeAt(i) - 48)
                root.levels = out.map(v => v / 9)
            }
        }
        onRunningChanged: if (!running) root.levels = new Array(root.bars).fill(0)
    }
}
