//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services
import "modules/viewport"
import "modules/pill"
import "modules/overview"
import "modules/session"
import "modules/wallpaper"
import "modules/team"
import "modules/frame"
import "modules/lock"
import "modules/screensaver"
import "modules/focus"
import "modules/shot"
import "modules/edge"
import "modules/dock"
import Quickshell.Hyprland

ShellRoot {
    id: root

    // 1280x720 virtual output is not part of the desk
    readonly property var desk: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")
    // wallpaper rotation, daily Wallhaven pick and the colour index live here
    readonly property var wallMore: WallMore
    readonly property var hyprMotion: HyprMotion       // window animation presets
    readonly property var breaks: Breaks               // break reminders
    readonly property var eq: Eq                       // system equalizer (restores itself at start)
    readonly property var lockState: Lock               // lock screen (re-locks after a restart while locked)
    readonly property var screensaver: Screensaver     // idle screensaver
    readonly property var toggles: Toggles             // SUPER+CTRL+O switch list
    readonly property var googlecal: GoogleCal       // Google Calendar sign-in
    readonly property var ccdock: CCDock             // control center icon buttons
    readonly property var profile: Profile           // control-center profile card
    readonly property var capsState: CapsState                 // caps lock OSD
    readonly property var brief: Brief               // day brief
    readonly property var usage: Usage               // Claude Code token usage
    readonly property var layouts: Layouts           // saved window layouts
    readonly property var crash: Crash                 // crash notices + diagnose
    readonly property var routines: Routines           // scheduled background tasks
    readonly property var agents: Agents               // coding-agent status chip
    readonly property var agent: Agent                 // "/" in Spotlight: talk to the desktop
    readonly property var confirm: Confirm             // accept-or-revert
    readonly property var polkit: PolkitAuth           // admin password prompts (when ownPolkit)
    readonly property var switcher: Switcher           // Alt-Tab window switcher
    readonly property var nightLight: NightLight       // night light (schedule runs from here)
    readonly property var steam: Steam                 // Steam download chip feed
    readonly property var rec: Rec                     // screen recorder
    readonly property var frecency: Frecency           // remembers launches for Spotlight
    readonly property var cal: Cal                     // calendar events + reminders
    readonly property var focus: Focus                 // focus mode
    readonly property var shots: Shots                 // screenshot island feed
    readonly property var notifs: Notifs               // notification island feed
    readonly property var clipboard: Clipboard          // clipboard history (Spotlight ";" search)
    readonly property var brightness: Brightness       // monitor brightness (ddcutil)
    readonly property var phone: Phone                 // KDE Connect phone status & actions
    readonly property var tvRemote: TvRemote           // TV remote (ADB)
    readonly property var themeSync: ThemeSync         // writes GTK/Kitty/Hyprland/template themes when ownTheme is on
    readonly property var sysHealth: SysHealth         // updates & failed systemd units
    readonly property var power: Power                 // CPU power profile switcher (performance / balanced / power-saver)

    Variants {
        id: viewports
        model: root.desk
        Viewport {}
    }

    // Clock of the scene only ticks while someone can see it (or the island is dancing to music).
    Timer {
        interval: 500; running: true; repeat: true; triggeredOnStart: true
        onTriggered: Scene.running = !Desk.gameMode && (Media.playing || viewports.instances.some(v => !v.covered))
    }

    // screen frame around the work monitors (or all), joined to Noctalia's bar and the pill
    Variants {
        model: root.desk.filter(s => Config.s.edgeLight || Config.s.frame === "all" || (Config.s.frame === "work" && !Desk.isViewport(s.name)))
        ScreenFrame { framed: Config.s.frame === "all" || (Config.s.frame === "work" && !Desk.isViewport(modelData.name)) }
    }

    // focus mode dims the screens you're not on
    Variants { model: Quickshell.screens.filter(s => s.name !== "WAYLAND-1"); FocusDim {} }

    // the work monitors get the dock-bar
    Variants {
        model: root.desk.filter(s => Array.from(Config.s.pillScreens).indexOf(s.name) >= 0)
        PillShell {}
    }

    // macOS Tahoe dock instead of the islands (Settings → Bottom style)
    Variants {
        model: Theme.dockMode ? root.desk.filter(s => Array.from(Config.s.pillScreens).indexOf(s.name) >= 0) : []
        TahoeDock {}
    }

    // hot-edge floating quick-actions drawer on the outermost right work monitor only
    Variants {
        model: {
            const ws = root.desk.filter(s => Array.from(Config.s.pillScreens).indexOf(s.name) >= 0)
            if (!ws.length) return []
            ws.sort((a, b) => (b.x ?? 0) - (a.x ?? 0))
            return [ws[0]]
        }
        EdgeDrawer {}
    }

    // the launcher is the pill's Spotlight state (modules/pill/Spotlight.qml)
    LazyLoader { active: Desk.overviewOpen; Overview {} }
    LockScreen {}
    Variants { model: Quickshell.screens.filter(s => s.name !== "WAYLAND-1"); ScreensaverWindow {} }
    LazyLoader { active: Desk.sessionOpen; Session {} }
    LazyLoader { active: Desk.pickerOpen; Picker {} }
    LazyLoader { active: Desk.teamOpen; TeamPanel {} }
    LazyLoader { active: Desk.walker; Walker {} }
    LazyLoader { active: Desk.annotatePath !== ""; Annotate {} }

    GlobalShortcut { appid: "glory"; name: "launcher"; description: "Toggle launcher"; onPressed: Desk.launcherOpen = !Desk.launcherOpen }

    GlobalShortcut { appid: "glory"; name: "overview"; description: "Toggle overview"; onPressed: Desk.overviewOpen = !Desk.overviewOpen }
    GlobalShortcut { appid: "glory"; name: "session"; description: "Toggle session menu"; onPressed: Desk.sessionOpen = !Desk.sessionOpen }

    GlobalShortcut { appid: "glory"; name: "wallpaper"; description: "Wallpaper picker"; onPressed: Desk.pickerOpen = !Desk.pickerOpen }
    GlobalShortcut { appid: "glory"; name: "team"; description: "Pokemon team"; onPressed: Desk.teamOpen = !Desk.teamOpen }
    IpcHandler {
        target: "team"
        function toggle(): void { Desk.teamOpen = !Desk.teamOpen }
        function sync(): void { Poke.refresh() }
        function walker(on: bool): void { Desk.walker = on }
        function leader(i: int): void { Poke.leader = i }
    }

    IpcHandler {
        target: "wall"
        function pick(): void { Desk.pickerTab = "library"; Desk.pickerOpen = !Desk.pickerOpen }
        function browse(): void { Desk.pickerTab = "wallhaven"; Desk.pickerOpen = true }
        function close(): void { Desk.pickerOpen = false }
        function set(path: string): void { Wall.applyPath(path, "all") }
        // target: all | DP-1 | DP-2 | HDMI-A-1 | span2 | span3
        function setOn(target: string, path: string): void { Wall.applyPath(path, target) }
        function state(): string { return JSON.stringify({ screens: Wall.screens, span: Wall.span, base: Wall.base, wsWalls: Wall.wsWalls, queue: Wall.queue.length, busy: Wall.busy }) }
        function forgetWs(id: string): void { Wall.forgetWs(id === "" ? undefined : id) }
        // give workspace <id> its own wallpaper (without focusing it)
        function setWs(id: string, path: string): void { Wall.setWs(id, path) }
        // several outputs at once, comma-separated: "DP-1,HDMI-A-1"
        function setMany(names: string, path: string): void { Wall.applyPath(path, names.split(",")) }
        function scene(): void { Wall.applyPath("scene", "all") }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { Desk.overviewOpen = !Desk.overviewOpen }
    }
    IpcHandler {
        target: "session"
        function toggle(): void { Desk.sessionOpen = !Desk.sessionOpen }
    }
    IpcHandler {
        target: "glory"
        function game(on: bool): void { Desk.gameForce = on }
        function petDemo(mode: string): void { Desk.petDemo = mode }
        function clips(): void { Desk.spotlightSeed = ";"; Desk.launcherOpen = false; Desk.launcherOpen = true }
        function shot(): void { shot.running = false; shot.running = true }
        function gameStatus(): string { return JSON.stringify({ paused: Desk.gameMode, noctalia: Desk.noctaliaGame, app: Desk.gameApp, focused: Desk.gameFocused, active: Hyprland.activeToplevel?.lastIpcObject?.class ?? Hyprland.activeToplevel?.wayland?.appId ?? "", rule: Config.s.gamePause, motion: Motion.scale, wave: Wave.running, scene: Scene.running }) }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { Desk.launcherOpen = !Desk.launcherOpen }
        function open(): void { Desk.launcherOpen = true }
        function close(): void { Desk.launcherOpen = false }
        // open Spotlight pre-filled, e.g. search "#" for the keybind sheet
        function search(text: string): void { Desk.spotlightSeed = text; Desk.launcherOpen = false; Desk.launcherOpen = true }
    }

    IpcHandler {
        target: "pill"
        function control(): void {
            if (Desk.pillState === "control") { Desk.pillState = ""; return }
            Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
            Desk.pillState = "control"
        }
        function close(): void { Desk.pillState = "" }
        // open a panel on a chosen monitor (so a screenshot never has to touch the TV): pill openOn DP-2 control
        function openOn(screen: string, state: string): void { Desk.pillScreen = screen; Desk.pillState = state }
        function settingsOn(screen: string, n: int): void { Desk.settingsTab = n; Desk.pillScreen = screen; Desk.pillState = "settings" }      // same, for a Settings tab
        function open(state: string): void { Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen; Desk.pillState = state }
        function settingsTab(n: int): void { Desk.settingsTab = n; Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen; Desk.pillState = "settings" }
        // open Settings with a search already typed in: pill settingsFind "lyrics"
        function settingsFind(q: string): void { Desk.settingsSeed = q; Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen; Desk.pillState = ""; Desk.pillState = "settings" }
        function settings(): void {
            if (Desk.pillState === "settings") { Desk.pillState = ""; return }
            Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
            Desk.pillState = "settings"
        }
        function state(): string { return Desk.pillState + "@" + Desk.pillScreen }
    }
    GlobalShortcut { appid: "glory"; name: "settings"; description: "GLORY settings"
        onPressed: {
            if (Desk.pillState === "settings") { Desk.pillState = ""; return }
            Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
            Desk.pillState = "settings"
        }
    }
    GlobalShortcut { appid: "glory"; name: "keys"; description: "Keybind cheat sheet"
        onPressed: { Desk.spotlightSeed = "#"; Desk.launcherOpen = false; Desk.launcherOpen = true }
    }
    GlobalShortcut { appid: "glory"; name: "clips"; description: "Clipboard history"
        onPressed: { Desk.spotlightSeed = ";"; Desk.launcherOpen = false; Desk.launcherOpen = true }
    }
    // region screenshot -> ~/Pictures/Screenshots + clipboard + the pill's shelf
    Process {
        id: shot
        command: ["sh", Quickshell.shellPath("scripts/shot.sh")]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p.startsWith("/")) Shelf.add(p) } }
    }
    GlobalShortcut { appid: "glory"; name: "record"; description: "Record a region (press again to stop)"; onPressed: Rec.toggle("region") }
    GlobalShortcut { appid: "glory"; name: "recordscreen"; description: "Record the whole screen (press again to stop)"; onPressed: Rec.toggle("screen") }
    GlobalShortcut { appid: "glory"; name: "toggles"; description: "Toggles menu"; onPressed: { Desk.spotlightSeed = "~"; Desk.launcherOpen = false; Desk.launcherOpen = true } }
    GlobalShortcut { appid: "glory"; name: "lock"; description: "Lock the screen"; onPressed: Lock.lock() }
    GlobalShortcut { appid: "glory"; name: "switcher"; description: "Window switcher (Alt-Tab)"; onPressed: Switcher.open_(1) }
    GlobalShortcut { appid: "glory"; name: "switcherprev"; description: "Window switcher, backwards"; onPressed: Switcher.open_(-1) }
    GlobalShortcut { appid: "glory"; name: "caffeine"; description: "Caffeine (keep the screen awake)"; onPressed: Caffeine.toggle() }
    GlobalShortcut { appid: "glory"; name: "nightlight"; description: "Night light"; onPressed: NightLight.toggle() }
    GlobalShortcut { appid: "glory"; name: "colorpick"; description: "Colour picker"; onPressed: Shots.pickColor() }
    GlobalShortcut { appid: "glory"; name: "ocr"; description: "Copy text from the screen (drag a region)"; onPressed: Shots.ocr("") }
    GlobalShortcut { appid: "glory"; name: "annotate"; description: "Annotate a region screenshot"; onPressed: Shots.annotateRegion() }
    GlobalShortcut { appid: "glory"; name: "lens"; description: "Circle-to-Search a screen region"; onPressed: Shots.lens("", "search") }
    GlobalShortcut { appid: "glory"; name: "translate"; description: "Translate text from a screen region"; onPressed: Shots.lens("", "translate") }
    GlobalShortcut { appid: "glory"; name: "shot"; description: "Region screenshot to the shelf"
        onPressed: { shot.running = false; shot.running = true }
    }
    function togglePill(st) {
        if (Desk.pillState === st) { Desk.pillState = ""; return }
        Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
        Desk.pillState = st
    }
    GlobalShortcut { appid: "glory"; name: "notes"; description: "Notes"; onPressed: root.togglePill("notes") }
    GlobalShortcut { appid: "glory"; name: "calendar"; description: "Calendar"; onPressed: root.togglePill("calendar") }
    GlobalShortcut { appid: "glory"; name: "tuner"; description: "Audio tuner"; onPressed: root.togglePill("tuner") }
    GlobalShortcut { appid: "glory"; name: "tv"; description: "TV remote"; onPressed: root.togglePill("tv") }
    GlobalShortcut { appid: "glory"; name: "brightnessup"; description: "Monitor brightness up"; onPressed: Brightness.step(0.05) }
    GlobalShortcut { appid: "glory"; name: "brightnessdown"; description: "Monitor brightness down"; onPressed: Brightness.step(-0.05) }
    GlobalShortcut { appid: "glory"; name: "focus"; description: "Focus mode"; onPressed: Focus.toggle() }
    GlobalShortcut { appid: "glory"; name: "notifs"; description: "Notification centre"; onPressed: root.togglePill("notifs") }
    GlobalShortcut { appid: "glory"; name: "shelf"; description: "Shelf"; onPressed: root.togglePill("shelf") }
    GlobalShortcut { appid: "glory"; name: "song"; description: "What's this song"
        onPressed: Recognize.start() }
    GlobalShortcut { appid: "glory"; name: "control"; description: "Control center"
        onPressed: {
            if (Desk.pillState === "control") { Desk.pillState = ""; return }
            Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
            Desk.pillState = "control"
        }
    }

    IpcHandler {
        target: "scene"
        function hour(h: real): void { Scene.hourOverride = h }
        function live(): void { Scene.hourOverride = -1 }
        function pause(): void { Scene.running = false }
        function resume(): void { Scene.running = true }
    }
}
