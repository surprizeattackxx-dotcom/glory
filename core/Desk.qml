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
    property string petDemo: ""                 // optional IPC override to preview pet reactions (hot|rain|snow|sunny|call|muted|rec|break|steam|syswarn|night)
    property string annotatePath: ""
    // the pill: which state it is morphed into ("" bar, "spotlight", "control") and on which monitor
    property string pillState: ""
    property string pillScreen: ""
    // Do-not-disturb follows Noctalia's (it owns notifications); GLORY's chimes obey it too
    property bool dnd: false
    readonly property string noctalia: Quickshell.env("HOME") + "/.local/opt/noctalia-kde/bin/noctalia"
    property bool hasNoctalia: false
    readonly property bool festive: Config.s.season === "on" || (Config.s.season === "auto" && new Date().getMonth() === 11)
    function holidayCountdown(now) {
        const d = now || new Date()
        const m = d.getMonth(), day = d.getDate()
        if (m === 11 && day === 25) return "Merry Christmas!"
        if (m === 11 && day === 24) return "Christmas Eve"
        if (m === 0 && day === 1) return "Happy New Year!"
        if (m === 11 && day > 25) {
            const left = 32 - day
            return left + (left === 1 ? " day" : " days") + " until New Year"
        }
        const target = new Date(d.getFullYear() + (m === 11 && day > 25 ? 1 : 0), 11, 25)
        const today = new Date(d.getFullYear(), m, day)
        const diff = Math.max(0, Math.round((target - today) / 86400000))
        return diff + (diff === 1 ? " day" : " days") + " until Christmas"
    }
    Process {
        id: noctaliaCheck
        running: true
        command: ["sh", "-c", "pgrep -x noctalia >/dev/null 2>&1"]
        onExited: code => root.hasNoctalia = (code === 0)
    }
    function setDnd(on) {
        dnd = on
        if (Config.s.ownNotifs) Config.s.dndSaved = on
        else if (hasNoctalia) Quickshell.execDetached([noctalia, "msg", "notification-dnd-set", on ? "on" : "off"])
    }
    // Launch user apps in their own systemd scope so restarting glory.service never kills them.
    function launch(cmd) {
        if (!cmd || !cmd.length) return
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--slice=app.slice", "--"].concat(cmd))
    }
    function launchEntry(entry) {
        if (!entry) return
        const cmd = entry.command
        if (cmd && cmd.length > 0) {
            const argv = Array.from(cmd)
            if (entry.runInTerminal) launch([Config.s.terminal || "kitty", "-e"].concat(argv))
            else launch(argv)
        } else {
            entry.execute()
        }
    }
    Connections { target: Config.s; function onDndSavedChanged() { if (Config.s.ownNotifs) root.dnd = Config.s.dndSaved } function onOwnNotifsChanged() { if (Config.s.ownNotifs) root.dnd = Config.s.dndSaved } }
    Process {
        id: dndPoll
        command: [root.noctalia, "msg", "notification-dnd-status"]
        stdout: StdioCollector { onStreamFinished: { const t = text.trim(); if (t === "on" || t === "off") root.dnd = t === "on" } }
    }
    Timer { interval: 4000; running: root.hasNoctalia && !Config.s.ownNotifs; repeat: true; triggeredOnStart: true; onTriggered: dndPoll.running = true }
    property string spotlightSeed: ""
    property string settingsSeed: ""
    property string pickerTab: "library"
    property int settingsTab: 0
    // spotlight opens on the focused monitor; launcherOpen stays the public toggle
    onLauncherOpenChanged: {
        if (launcherOpen) { pillScreen = Hyprland.focusedMonitor?.name ?? pillScreen; pillState = "spotlight" }
        else if (pillState === "spotlight") pillState = ""
    }
    onPillStateChanged: if (pillState !== "spotlight" && launcherOpen) launcherOpen = false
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
    // GLORY's own detection (works with or without Noctalia): known game launchers / emulators, Steam's steam_app_<id>,
    // gamescope, and Windows executables running under Wine/Proton
    readonly property var gameClasses: ["gamescope", "steam_app_", "cs2", "dota2", "hl2_linux", "minecraft", "retroarch", "yuzu", "ryujinx",
                                        "rpcs3", "pcsx2", "dolphin-emu", "duckstation", "cemu", "xemu", "lutris", "heroic"]
    function isGameClass(cl) {
        cl = (cl ?? "").toLowerCase()
        return cl !== "" && (cl.endsWith(".exe") || gameClasses.some(g => cl === g || cl.startsWith(g)))
    }
    readonly property bool standaloneGame: {
        for (const t of Hyprland.toplevels.values)
            if (isGameClass(t.lastIpcObject?.class ?? t.wayland?.appId)) return true
        return false
    }
    readonly property string standaloneGameApp: {
        const c = (Hyprland.activeToplevel?.lastIpcObject?.class ?? Hyprland.activeToplevel?.wayland?.appId ?? "")
        return isGameClass(c) ? c : ""
    }
    readonly property bool effectiveGame: noctaliaGame || standaloneGame
    readonly property bool effectiveFocused: gameFocused || standaloneGameApp !== ""
    readonly property bool gameMode: gameForce || (Config.s.gamePause === "noctalia" && effectiveGame)
                                     || (Config.s.gamePause === "focused" && effectiveGame && effectiveFocused)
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
    Timer { interval: 3000; running: root.hasNoctalia; repeat: true; triggeredOnStart: true; onTriggered: gamePoll.running = true }
    onGameModeChanged: console.info("glory: game mode", gameMode ? "on" : "off", gameApp)

    // which monitor plays which role (configured in Config.s)
    readonly property string viewport: Config.s.viewportScreen || "HDMI-A-1"
    readonly property var helm: Array.from(Config.s.helmScreens)
    readonly property var deck: Array.from(Config.s.deckScreens)
    function isViewport(name) { return name === viewport }
    function displayName(name) { return isViewport(name) ? "TV" : name }
    function roleOf(name) { return isViewport(name) ? "viewport" : helm.indexOf(name) >= 0 ? "helm" : deck.indexOf(name) >= 0 ? "deck" : "extra" }

    // Rebuilt shell sits beside Noctalia while testing; this switch decides who owns the notification bus.
    // ---- quiet hours (DND schedule) ----
    property int _dndTick: 0
    property bool _dndLastSched: false
    function _minutes(hhmm) { const p = String(hhmm ?? "").split(":"); return (parseInt(p[0]) || 0) * 60 + (parseInt(p[1]) || 0) }
    readonly property bool dndScheduled: {
        _dndTick
        if (!Config.s.dndAuto) return false
        const n = new Date(), m = n.getHours() * 60 + n.getMinutes(), a = _minutes(Config.s.dndFrom), b = _minutes(Config.s.dndTo)
        return a === b ? false : (a < b ? (m >= a && m < b) : (m >= a || m < b))
    }
    onDndScheduledChanged: {
        if (!Config.s.dndAuto) return
        if (dndScheduled !== _dndLastSched) {
            _dndLastSched = dndScheduled
            setDnd(dndScheduled)
        }
    }
    Timer { interval: 30000; running: Config.s.dndAuto; repeat: true; triggeredOnStart: true; onTriggered: root._dndTick++ }

    IpcHandler {
        target: "desk"
        function dnd(on: bool): void { root.setDnd(on) }
        function dndToggle(): void { root.setDnd(!root.dnd) }
        function bar(hidden: bool): void { Config.s.barHidden = hidden }
        function barToggle(): void { Config.s.barHidden = !Config.s.barHidden }
        function state(): string { return JSON.stringify({ dnd: root.dnd, dndAuto: Config.s.dndAuto, dndScheduled: root.dndScheduled, barHidden: Config.s.barHidden }) }
    }
}
