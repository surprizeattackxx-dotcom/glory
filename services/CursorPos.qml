pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Pointer position in global layout px, streamed from Hyprland (scripts/cursor-stream.py,
// from sudarshanmg/liquid-glass, MIT). Click-through layers never get pointer events, so the
// edge light follows the cursor through this. Runs only while something wants it.
Singleton {
    id: root
    property real x: 0
    property real y: 0
    property int users: 0
    readonly property bool wanted: users > 0 && !Desk.gameMode
    Process {
        running: root.wanted
        command: ["python3", "-u", Quickshell.shellPath("scripts/cursor-stream.py")]
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(" ")
                if (p.length === 2) { root.x = +p[0]; root.y = +p[1] }
            }
        }
    }
}
