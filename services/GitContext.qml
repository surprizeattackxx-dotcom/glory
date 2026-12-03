pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Context-aware Git branch + dirty indicator for the focused terminal or editor window.
Singleton {
    id: root

    property string branch: ""
    property bool dirty: false
    property string repo: ""

    readonly property var _codeClasses: ["kitty", "alacritty", "konsole", "foot", "wezterm", "code", "codium", "cursor", "antigravity", "zed", "kate", "neovide", "obsidian"]
    readonly property var activeTop: Hyprland.activeToplevel
    readonly property int activePid: activeTop?.lastIpcObject?.pid ?? 0
    readonly property string activeClass: (activeTop?.wayland?.appId ?? activeTop?.lastIpcObject?.class ?? "").toLowerCase()
    readonly property bool isCodeWin: activePid > 0 && _codeClasses.some(c => activeClass.includes(c))

    Process {
        id: probeP
        property int pid: 0
        command: ["sh", "-c",
            "p=\"$1\"; " +
            "cpid=$(pgrep -P \"$p\" 2>/dev/null | head -1); " +
            "dir=$(readlink -f \"/proc/${cpid:-$p}/cwd\" 2>/dev/null); " +
            "[ -d \"$dir\" ] || exit 0; " +
            "br=$(git -C \"$dir\" rev-parse --abbrev-ref HEAD 2>/dev/null) || exit 0; " +
            "top=$(basename \"$(git -C \"$dir\" rev-parse --show-toplevel 2>/dev/null)\" 2>/dev/null); " +
            "st=$(git -C \"$dir\" status --porcelain --ignore-submodules -uno 2>/dev/null | head -n1); " +
            "printf '%s\\t%s\\t%s\\n' \"$br\" \"${st:+1}\" \"$top\"",
            "sh", String(probeP.pid)
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (!t) { root.branch = ""; root.dirty = false; root.repo = ""; return }
                const p = t.split("\t")
                root.branch = p[0] ?? ""
                root.dirty = (p[1] ?? "") === "1"
                root.repo = p[2] ?? ""
            }
        }
    }

    Timer { id: debounce; interval: 450; onTriggered: root.refresh() }
    Timer { interval: 15000; running: Config.s.showGitChip && root.isCodeWin; repeat: true; onTriggered: root.refresh() }

    onActivePidChanged: {
        if (!Config.s.showGitChip || !isCodeWin) { branch = ""; dirty = false; repo = ""; return }
        debounce.restart()
    }

    function refresh() {
        if (!Config.s.showGitChip || !isCodeWin) { branch = ""; dirty = false; repo = ""; return }
        if (probeP.running) return
        probeP.pid = activePid
        probeP.running = true
    }
}
