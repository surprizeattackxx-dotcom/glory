pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// GLORY settings, saved to ~/.config/glory/settings.json (written on every change,
// re-read when the file is edited by hand). Use as Config.s.<name>.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("HOME") + "/.config/glory"
    readonly property alias s: adapter
    property bool loaded: false

    // defaults, so Settings can offer "reset"
    FileView {
        id: file
        path: root.dir + "/settings.json"
        watchChanges: true
        atomicWrites: true
        // Writes are debounced, and our own writes don't trigger a reload: otherwise a burst
        // of changes (place + lat + lon) gets clobbered half-way by the reload of the first.
        onFileChanged: if (Date.now() - root.lastWrite > 1500) reload()
        onLoaded: root.loaded = true
        onAdapterUpdated: saveT.restart()
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) {
                Quickshell.execDetached(["mkdir", "-p", root.dir])
                firstWrite.start()
            }
            root.loaded = true
        }

        JsonAdapter {
            id: adapter
            // ---- look ----
            property real uiScale: 1.6            // Theme.ui
            property real motion: 1.0             // 1 full, 0.5 calm, 0 off
            property string gamePause: "focused"        // noctalia | focused | off
            property bool livePreview: false            // picker: preview on the real screens while browsing
            property bool spotRise: true                // spotlight lifts off to the middle of the screen
            property string osdStyle: "dial"            // pill | dial (glass knob in the middle of the screen)
            property bool edgeLight: true               // prism edge light on windows + panels, follows the cursor
            property string skin: "chill"               // chill | glass | neon | block
            property string frame: "work"               // off | work | all: band around the screen
            property real frameWidth: 6                 // px at 4K / ui scale
            property real frameOpacity: 0.92
            property bool wavy: true                    // wavy progress rings / lines (song, timers, TV)
            property bool liquid: true            // squash and stretch on morphs
            property bool lean: true              // pill leans toward the cursor
            // ---- pill ----
            property list<string> pillScreens: ["DP-1", "DP-2"]
            property string viewportScreen: "HDMI-A-1"
            property list<string> helmScreens: ["DP-1"]
            property list<string> deckScreens: ["DP-2"]
            property bool gauge: true
            property bool gaugeCpu: true
            property bool gaugeVram: true
            property bool gaugeRam: true
            property bool osd: true
            property bool hideNoctaliaOsd: false        // mute Noctalia's own volume/brightness OSD while GLORY's is on (runtime toggle, not a config edit)
            property bool showCcButton: true            // Control Center button on the centre island
            property bool showBell: true                // notification centre button on the right island
            property string calSource: "noctalia"        // noctalia (its synced calendar, via the glory-calendar plugin) | ical (a feed link)
            property var calMeta: ({})                  // per calendar: { <feed key>: { color, on } }
            property string calIcs: ""                  // iCal feed URL(s): Google Calendar's secret address in iCal format
            property int calRemindMin: 10               // reminder island this long before an event (0 = off)
            property bool weekMon: false                // calendar weeks start on Monday
            property int focusMin: 25                   // Focus mode length
            property bool focusDim: true                // Focus dims the screens you're not on
            property bool ccLively: true                // classic Control Center with springy presses, bead sliders, rising tiles
            property bool ccLiquid: false               // Control Center as floating glass cards (no slab), springy tiles, rising entrance
            property bool eqAuto: true                  // the equalizer preset follows the app that is playing (learns from what you pick)
            property string recMonitor: "DP-2"          // the monitor the screen recorder captures (the portal remembers one monitor)
            property string lockPamDir: ""              // PAM config folder for the lock screen ("" = GLORY's own pam/ folder)
            property string lockPam: "password"         // PAM service file name in that folder
            property bool lockTest: false               // lets IPC try a password (tests with a throw-away PAM config only)
            property bool lockOnSuspend: true           // lock the screen when the machine suspends (logind PrepareForSleep)
            property int lockIdleMin: 0                 // lock after this many idle minutes (0 = never)
            property bool ownNotifs: false              // GLORY is the notification daemon (Noctalia's enable_daemon must be false: scripts/cutover.sh)
            property bool ownPolkit: false              // GLORY shows the admin-password prompts (Noctalia's polkit_agent must be false)
            property bool ownTheme: false               // GLORY writes GTK / Kitty / Hyprland / user template colours from its palette
            property list<string> tplDisabled: []       // disabled theme template IDs (gtk, kitty, hypr, rofi, ...)
            property bool dndSaved: false               // Do Not Disturb, remembered when GLORY owns notifications
            property bool dndAuto: false                // quiet hours: auto-toggle DND between dndFrom and dndTo
            property string dndFrom: "23:00"
            property string dndTo: "07:00"
            property bool barHidden: false              // hide the resting pill bar (SUPER+SHIFT+B)
            property bool nightAuto: false              // night light on a schedule (between nightFrom and nightTo)
            property string nightFrom: "20:00"
            property string nightTo: "07:00"
            property int nightK: 3800                   // night light temperature in Kelvin (lower = warmer)
            property string agentModel: "sonnet"        // Claude model for the "/" agent: sonnet | opus | haiku
            property string agyModel: "gemini-4-carbon-low"   // Antigravity model id (agy models)
            property string agentBackend: "claude"      // who answers the "/" desktop agent: claude | agy (Antigravity / Gemini)
            property bool showVpn: true                 // a lock badge on the network module while a VPN is connected
            property bool notifAppColor: true           // each app's notifications get their own accent colour
            property var ccDock: []                     // control center icon buttons, in order (empty = the default eight)
            property bool settingsSolid: true           // a firm background behind the Settings panel (glass skins are see-through)
            property string ccLayout: "tahoe"           // control center layout: tahoe | new | classic
            property string bottomStyle: "pill"         // bottom of the work monitors: pill (the islands) | dock (macOS Tahoe dock)
            property var dockApps: []                   // dock: pinned desktop ids in order (empty = your most used apps)
            property int dockIcon: 48                   // dock tile size in points (Tahoe default 48)
            property bool dockTrash: true               // dock: Trash at the right end
            property bool dockCc: true                  // dock: a Control Center button beside the Trash
            property bool dockDownloads: true           // dock: the Downloads stack beside the Trash
            property string dockStack: "fan"            // Downloads opens as: fan | grid | auto (fan up to 12 items)
            property bool ccProfile: true               // profile card at the top of the control center
            property string avatarPath: ""              // empty = ~/.face.icon, else this image
            property string profileName: ""             // empty = the account's full name
            property bool dragVolume: true              // right-button drag on the pill sets the volume
            property bool capsOsd: true                 // pill OSD when Caps Lock changes
            property bool screensaverSkipAudio: true    // no screensaver while something is playing sound (a video in a browser, a player)
            property int screensaverMin: 10             // idle minutes before the screensaver (0 = never)
            property string screensaverStyle: "both"    // stars | art | both
            property string screensaverScene: "mix"     // mix (changes every few minutes) | donut | rain | life | aurora | fish | fire | cat | cup | glory
            property bool crashWatch: true              // a notice when an app crashes (nothing leaves the machine until you click Diagnose)
            property bool agentIsland: true             // coding agents (Claude Code hooks): a chip beside the clock + a notice when one finishes
            property bool dlIsland: true                // Steam downloads: a chip with progress + speed beside the clock, and a notice when a game is ready
            property bool shotIsland: true              // screenshots (clipboard image) pop a thumbnail with Save / Annotate / Open
            property bool notifIsland: true             // incoming notifications grow the pill (Noctalia keeps its own)
            property real notifMs: 5000
            property bool splashes: true                // device connected / output changed / DND
            property bool privacy: true                 // red dot when the mic / camera / screen is in use
            property bool beatGlow: true                // pill outline flashes on bass hits
            property bool glance: true                  // hover now-playing -> player + lyrics
            property bool lyricsInPill: true            // current lyric line replaces the title at rest
            property string wsStyle: "circles"          // circles | pacman
            property string season: "auto"              // auto (December) | on | off
            property bool petSantaHat: true             // Santa hat on the pixel cat while holiday mode is on
            property bool holidayCountdown: true        // Christmas / New Year countdown on TV & lock screen
            property bool lockSnow: true                // gentle snowfall on the lock screen while holiday mode is on
            property bool showStreak: true              // GitHub streak flame in the right pill
            property bool wsPreviews: true              // hover a workspace -> live window previews
            property bool shockwave: true               // rings leave the pill on hard bass hits
            property bool ghosts: true                  // Pac-Man ghosts on busy workspaces
            property bool goo: true                     // liquid necks between islands while morphing
            property bool shelf: true                   // drop files on the pill
            property bool clipHist: true                // clipboard history (Spotlight ;prefix)
            property bool screenTime: true              // count the focused app per day (Spotlight "screen time")
            property bool showNotes: true               // open-notes count in the right pill
            property bool showGitChip: true             // active Git branch chip when a terminal/editor is focused
            property bool showPet: true                 // pixel pet companion in the center pill
            property string petSpecies: "cat"           // cat | dog | fox | frog | ghost | slime | dino | bot | owl | axolotl
            property bool petReactions: true            // react to weather, temps, Discord calls, recording, Steam & breaks
            property bool showDiscordCall: true         // pulsing Discord voice call chip in the center pill
            property bool edgeDrawer: true              // hot-edge floating quick actions on work monitors
            property bool mixer: true                   // per-app volumes in the Control Center
            property int osdMs: 1600
            // ---- modules ----
            property bool showWorkspaces: true
            property bool showAppIcons: true
            property bool showTaskbar: true             // open windows on this screen's active workspace
            property bool showVolume: true
            property bool showBrightness: true          // monitor brightness (ddcutil)
            property int ddcDisplay: 1                  // ddcutil --display index
            property bool showNetwork: true
            property bool showPhone: true               // KDE Connect phone chip (battery / ping / clipboard)
            property bool showTv: true                  // TV remote chip (ADB)
            property bool showUpdates: true             // updates & failed units chip in the right island
            property string tvAddr: "192.168.1.103:5555"
            property string tvAdb: "~/.local/opt/platform-tools-dl/platform-tools/adb"
            property bool showStats: false              // CPU · GPU on the right island (the centre peek shows usage)
            property bool showMedia: true
            property bool showWave: true
            property bool showTray: true
            property bool showWeather: true
            property bool showClockRing: true
            property bool clock24: false
            property bool showDate: false
            // ---- weather ----
            property string place: "Detroit"
            property real lat: 42.33
            property real lon: -83.05
            property bool fahrenheit: true
            // ---- spotlight ----
            property string searchEngine: "duckduckgo"   // duckduckgo | google | brave | startpage
            property string terminal: "kitty"
            property bool searchWindows: true
            // ---- activities ----
            property bool timerSound: true
            property bool approvals: true
            property int approvalSeconds: 30
            property bool approveInTerminal: false      // also ask in the pill when a terminal is focused
            // ---- wallpaper ----
            property string depthClock: "tv"            // off | tv | all: big clock behind the wallpaper character
            property string ambient: "auto"             // off | auto (weather) | snow | rain | dust, behind the character
            property string wallViz: "all"              // off | tv | all: music bars behind the wallpaper character
            property bool rimGlow: true                 // soft glow around the character
            property bool wallPulse: true               // background behind the character pulses with the bass
            property bool focusBlur: true               // blur + dim the wallpaper while windows are open
            property bool tvNowPlaying: true            // big album art + lyrics on the TV while music plays
            property bool tvAmbient: true               // weather & next calendar event on the TV when idle
            property int breakMin: 60                    // 0 off, else minutes of nonstop use before a nudge
            property string spotStyle: "list"           // list | hex (honeycomb app grid)
            property bool spotScroll: true              // launcher: draggable scrollbar + wheel moves the selection
            property string askModel: "sonnet"          // haiku | sonnet | opus for Spotlight "@"
            property string colorSource: "noctalia"     // noctalia (saved palette.json) | wallpaper
            property string paletteName: "Noctalia Dark" // active swatch name in Settings -> Look -> Palettes
            property string winMotion: "yours"         // yours | glory | snappy | calm | bouncy (Hyprland window animations)
            property int rotateMin: 0                   // 0 off, else minutes between random wallpapers
            property bool dailyWallhaven: false         // fetch a fresh Wallhaven pick every morning
            property bool outline: true                 // outline-first transition (character cut-out)
            property bool outlineWarm: true             // pre-cut the whole folder in the background
            property int outlineWait: 10                // seconds to wait for an uncached cut-out
            // ---- desktop widgets ----
            property bool desktopWidgets: true          // draggable widgets on work monitors
            property bool dwClock: true
            property bool dwWeather: true
            property bool dwMedia: true
            property bool dwStats: true
            property bool dwViz: true
            property bool dwPet: true
            property var dwPos: ({})                    // { "<screen>:<id>": { x: 0..1, y: 0..1 } }
        }
    }
    Timer { id: firstWrite; interval: 300; onTriggered: { root.lastWrite = Date.now(); file.writeAdapter() } }
    property real lastWrite: 0
    Timer { id: saveT; interval: 250; onTriggered: { root.lastWrite = Date.now(); file.writeAdapter() } }

    readonly property var engines: ({
        duckduckgo: { name: "DuckDuckGo", url: "https://duckduckgo.com/?q=" },
        google: { name: "Google", url: "https://www.google.com/search?q=" },
        brave: { name: "Brave Search", url: "https://search.brave.com/search?q=" },
        startpage: { name: "Startpage", url: "https://www.startpage.com/do/search?q=" }
    })
    function engine() { return engines[s.searchEngine] ?? engines.duckduckgo }

    function toggleScreen(name) {
        const l = Array.from(s.pillScreens)
        const i = l.indexOf(name)
        if (i >= 0) { if (l.length > 1) l.splice(i, 1) } else l.push(name)
        s.pillScreens = l
    }

    function toggleTpl(id) {
        const l = Array.from(s.tplDisabled)
        const i = l.indexOf(id)
        if (i >= 0) l.splice(i, 1); else l.push(id)
        s.tplDisabled = l
    }

    IpcHandler {
        target: "config"
        // value is JSON (true, 1.5, "text", ["DP-1"]); bare words are taken as strings
        function set(key: string, value: string): string {
            if (!(key in root.s)) return "unknown key " + key
            let v; try { v = JSON.parse(value) } catch (e) { v = value }
            root.s[key] = v
            return key + " = " + JSON.stringify(root.s[key])
        }
        function get(key: string): string { return JSON.stringify(root.s[key]) }
    }

    function resetAll() {
        Quickshell.execDetached(["sh", "-c", 'mv -f "$1" "$1.bak" 2>/dev/null; true', "sh", file.path])
        resetTimer.start()
    }
    Timer { id: resetTimer; interval: 200; onTriggered: Quickshell.reload(true) }
}
