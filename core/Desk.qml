pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Cross-module UI state; flipped by IPC and global shortcuts.
Singleton {
    id: root
    property bool launcherOpen: false
    property bool overviewOpen: false
    property bool sessionOpen: false
    property bool pickerOpen: false
    property bool teamOpen: false
    property bool walker: false
    property bool controlOpen: false
    // the pill: which state it is morphed into ("" bar, "spotlight", "control") and on which monitor
    property string pillState: ""
    property string pillScreen: ""
    // Do-not-disturb follows Noctalia's (it owns notifications); GLORY's chimes obey it too
    property bool dnd: false
    readonly property string noctalia: Quickshell.env("HOME") + "/.local/opt/noctalia-kde/bin/noctalia"
    function setDnd(on) { dnd = on; Quickshell.execDetached([noctalia, "msg", "notification-dnd-set", on ? "on" : "off"]) }
    Process {
        id: dndPoll
        command: [root.noctalia, "msg", "notification-dnd-status"]
        stdout: StdioCollector { onStreamFinished: { const t = text.trim(); if (t === "on" || t === "off") root.dnd = t === "on" } }
    }
    Timer { interval: 4000; running: true; repeat: true; triggeredOnStart: true; onTriggered: dndPoll.running = true }
    property string spotlightSeed: ""
    property string pickerTab: "library"
    property int settingsTab: 0
    // spotlight opens on the focused monitor; launcherOpen stays the public toggle
    onLauncherOpenChanged: {
        if (launcherOpen) { pillScreen = Hyprland.focusedMonitor?.name ?? pillScreen; pillState = "spotlight" }
        else if (pillState === "spotlight") pillState = ""
    }
    onPillStateChanged: if (pillState !== "spotlight" && launcherOpen) launcherOpen = false
    property string focusedScreen: ""              // name of the monitor that has focus
    // Game mode: GLORY pauses its effects (animations, wallpaper extras, visualizer capture,
    // rotation, background CPU jobs). It follows Noctalia's game mode, which detects games itself.
    //   Config.s.gamePause: "noctalia" = whenever Noctalia's game mode is on
    //                       "focused"  = only while the game's window has focus (idle games in the
    //                                    background don't pause anything)
    //                       "off"      = never
    property bool noctaliaGame: false
    property string gameApp: ""
    readonly property bool gameFocused: {
        const c = (Hyprland.activeToplevel?.lastIpcObject?.class ?? Hyprland.activeToplevel?.wayland?.appId ?? "").toLowerCase()
        return c !== "" && gameApp !== "" && (c === gameApp.toLowerCase() || c.indexOf(gameApp.toLowerCase()) >= 0 || gameApp.toLowerCase().indexOf(c) >= 0)
    }
    property bool gameForce: false                 // `glory game true` from IPC
    readonly property bool gameMode: gameForce || (Config.s.gamePause === "noctalia" && noctaliaGame)
                                     || (Config.s.gamePause === "focused" && noctaliaGame && gameFocused)
    Process {
        id: gamePoll
        command: [root.noctalia, "msg", "game-mode", "status"]
        // "on (auto) Melvor2" / "off (auto)" / "on (manual)"
        stdout: StdioCollector { onStreamFinished: {
            const t = text.trim(), m = t.match(/^(on|off)\b(?:\s*\([^)]*\))?\s*(.*)$/)
            if (!m) return
            root.noctaliaGame = m[1] === "on"
            root.gameApp = m[2] || ""
        } }
    }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: gamePoll.running = true }
    onGameModeChanged: console.info("glory: game mode", gameMode ? "on" : "off", gameApp)
    // Noctalia still draws a 60px top bar on the work monitors; GLORY floats below it until that is switched off
    property int topInset: 64

    // which monitor plays which role
    readonly property string viewport: "HDMI-A-1"
    readonly property var helm: ["DP-1"]
    readonly property var deck: ["DP-2"]
    function roleOf(name) { return name === viewport ? "viewport" : helm.indexOf(name) >= 0 ? "helm" : deck.indexOf(name) >= 0 ? "deck" : "extra" }

    // Rebuilt shell sits beside Noctalia while testing; this switch decides who owns the notification bus.
    property bool ownNotifications: false
}
