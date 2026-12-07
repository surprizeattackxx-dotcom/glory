pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Profile card data for the Control Center (idea: Noctalia's Home tab): name, user@host, uptime, versions, avatar.
Singleton {
    id: root
    property string user: Quickshell.env("USER") || "user"
    property string host: ""
    property string fullName: ""
    property string hyprVersion: ""
    property real uptimeSec: 0

    readonly property string name: Config.s.profileName || fullName || user
    readonly property string initial: (name.trim()[0] || "?").toUpperCase()
    // the avatar: the one chosen in Settings, else ~/.face.icon / ~/.face (the usual place), else none (a coloured initial is drawn)
    property string faceFound: ""
    readonly property string avatar: Config.s.avatarPath || faceFound
    readonly property string uptimeText: {
        const m = Math.floor(uptimeSec / 60), d = Math.floor(m / 1440), h = Math.floor((m % 1440) / 60), mm = m % 60
        return "up " + (d ? d + "d " : "") + (h ? h + "h " : "") + mm + "m"
    }

    Process {
        running: true
        command: ["sh", "-c", "uname -n; getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1; hyprctl version 2>/dev/null | sed -n 's/^Hyprland \\([0-9.]*\\).*/\\1/p' | head -1; for f in \"$HOME/.face.icon\" \"$HOME/.face\"; do [ -f \"$f\" ] && { echo \"$f\"; break; }; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n")
                root.host = l[0] || ""; root.fullName = l[1] || ""; root.hyprVersion = l[2] || ""; root.faceFound = l[3] || ""
            }
        }
    }
    FileView { id: up; path: "/proc/uptime"; printErrors: false; onLoaded: root.uptimeSec = parseFloat(text().split(" ")[0]) || 0 }
    Timer { interval: 30000; repeat: true; running: true; triggeredOnStart: true; onTriggered: up.reload() }

    // Choose an avatar with the system file dialog (zenity); the path is stored as-is, nothing is copied
    function pickAvatar() { if (!chooser.running) chooser.running = true }
    Process {
        id: chooser
        command: ["zenity", "--file-selection", "--title=Choose an avatar", "--file-filter=Images | *.png *.jpg *.jpeg *.webp *.gif", "--filename=" + Quickshell.env("HOME") + "/Pictures/"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) Config.s.avatarPath = p } }
    }

    IpcHandler {
        target: "profile"
        function state(): string { return JSON.stringify({ name: root.name, user: root.user, host: root.host, uptime: root.uptimeText, hypr: root.hyprVersion, avatar: root.avatar }) }
        function pick(): void { root.pickAvatar() }
    }
}
