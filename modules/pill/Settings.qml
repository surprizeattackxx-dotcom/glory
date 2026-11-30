import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Settings state of the pill: tab rail on the left, live controls on the right.
// Everything saves instantly to ~/.config/glory/settings.json (core/Config.qml).
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(780)
    implicitHeight: Theme.px(520)
    onActiveChanged: if (active) forceActiveFocus()
    Keys.onEscapePressed: done()
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Tab || e.key === Qt.Key_Down && (e.modifiers & Qt.ControlModifier)) { Desk.settingsTab = (Desk.settingsTab + 1) % tabs.length; e.accepted = true }
        else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Up && (e.modifiers & Qt.ControlModifier)) { Desk.settingsTab = (Desk.settingsTab + tabs.length - 1) % tabs.length; e.accepted = true }
    }

    readonly property var tabs: [
        { name: "Look", glyph: "\uf1fc" },
        { name: "Pill", glyph: "\uf2d0" },
        { name: "Modules", glyph: "\uf009" },
        { name: "Weather", glyph: "\ue30d" },
        { name: "Spotlight", glyph: "\uf002" },
        { name: "Activities", glyph: "\uf253" },
        { name: "Wallpaper", glyph: "\uf03e" },
        { name: "About", glyph: "\uf05a" }
    ]
    Connections { target: Desk; function onSettingsTabChanged() { page.contentY = 0 } }

    // ---- controls ---------------------------------------------------------
    component Section: Text {
        width: parent ? parent.width : 0
        topPadding: Theme.px(10); bottomPadding: Theme.px(2)
        color: Theme.primary
        font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1.2); capitalization: Font.AllUppercase }
    }

    component Row2: Item {
        id: r
        property string label: ""
        property string hint: ""
        default property alias control: slot.data
        width: parent ? parent.width : 0
        height: Math.max(Theme.px(44), txt.implicitHeight + Theme.px(14))
        Rectangle { anchors.fill: parent; radius: Theme.px(10); color: hov.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent" }
        HoverHandler { id: hov }
        Column {
            id: txt
            anchors { left: parent.left; leftMargin: Theme.px(10); right: slot.left; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
            Text { width: parent.width; text: r.label; color: Theme.pillText; elide: Text.ElideRight
                font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium } }
            Text { width: parent.width; visible: r.hint !== ""; text: r.hint; color: Theme.pillDim; wrapMode: Text.WordWrap
                font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }
        Item {
            id: slot
            anchors { right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
            width: childrenRect.width; height: childrenRect.height
        }
    }

    component Switch: MouseArea {
        id: sw
        property bool on: false
        signal toggled()
        width: Theme.px(40); height: Theme.px(22)
        cursorShape: Qt.PointingHandCursor
        onClicked: toggled()
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: sw.on ? Theme.primary : Qt.rgba(1, 1, 1, 0.12)
            Behavior on color { ColorAnimation { duration: 160 } }
            Rectangle {
                width: parent.height - Theme.px(6); height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: sw.on ? parent.width - width - Theme.px(3) : Theme.px(3)
                color: sw.on ? Theme.pitch : Theme.pillText
                Behavior on x { SpringAnimation { spring: 5; damping: 0.32 } }
            }
        }
    }

    component Toggle: Row2 {
        id: tg
        property string key: ""
        Switch { on: Config.s[tg.key] === true; onToggled: Config.s[tg.key] = !Config.s[tg.key] }
    }

    component Choice: Row2 {
        id: ch
        property string key: ""
        property var options: []          // [{ v, t }]
        Row {
            spacing: Theme.px(4)
            Repeater {
                model: ch.options
                delegate: MouseArea {
                    id: opt
                    required property var modelData
                    readonly property bool on: Config.s[ch.key] === modelData.v
                    width: lbl.implicitWidth + Theme.px(18); height: Theme.px(26)
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: Config.s[ch.key] = modelData.v
                    Rectangle {
                        anchors.fill: parent; radius: height / 2
                        color: opt.on ? Theme.pillText : Qt.rgba(1, 1, 1, opt.containsMouse ? 0.12 : 0.07)
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }
                    Text { id: lbl; anchors.centerIn: parent; text: opt.modelData.t
                        color: opt.on ? Theme.pitch : Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: opt.on ? Font.Bold : Font.Normal } }
                }
            }
        }
    }

    component Slide: Row2 {
        id: sl
        property string key: ""
        property real from: 0
        property real to: 1
        property real step: 0.1
        property var fmt: v => String(v)
        readonly property real value: Config.s[key] ?? from
        function set(x) {
            const raw = from + Math.max(0, Math.min(1, x)) * (to - from)
            Config.s[key] = Math.round(raw / step) * step
        }
        Row {
            spacing: Theme.px(10)
            Item {
                width: Theme.px(170); height: Theme.px(22)
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                    height: Theme.px(5); radius: height / 2; color: Qt.rgba(1, 1, 1, 0.12)
                    Rectangle { height: parent.height; radius: height / 2; color: Theme.pillText
                        width: parent.width * (sl.value - sl.from) / (sl.to - sl.from) } }
                Rectangle { width: Theme.px(14); height: width; radius: width / 2; color: Theme.pillText
                    anchors.verticalCenter: parent.verticalCenter
                    x: (parent.width - width) * (sl.value - sl.from) / (sl.to - sl.from) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onPressed: m => sl.set(m.x / width)
                    onPositionChanged: m => { if (pressed) sl.set(m.x / width) } }
            }
            Text { width: Theme.px(52); horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                text: sl.fmt(sl.value); color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(11); features: { "tnum": 1 } } }
        }
    }

    component Field: Rectangle {
        id: fld
        property alias text: inp.text
        property string placeholder: ""
        signal accepted()
        width: Theme.px(220); height: Theme.px(30); radius: Theme.px(8)
        color: Theme.pitchCard
        border.width: 1; border.color: inp.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.10)
        TextInput {
            id: inp
            anchors { fill: parent; leftMargin: Theme.px(10); rightMargin: Theme.px(10) }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.pillText; selectionColor: Theme.primary; clip: true
            font { family: Theme.fontMono; pixelSize: Theme.px(12) }
            onAccepted: fld.accepted()
            Keys.onEscapePressed: root.done()
            Text { visible: !inp.text && !inp.activeFocus; anchors.verticalCenter: parent.verticalCenter
                text: fld.placeholder; color: Theme.pillDim; font: inp.font }
        }
    }

    component Btn: MouseArea {
        id: b
        property string label: ""
        property color tint: Theme.pillText
        width: t.implicitWidth + Theme.px(22); height: Theme.px(28)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, b.containsMouse ? 0.13 : 0.07) }
        Text { id: t; anchors.centerIn: parent; text: b.label; color: b.tint
            font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium } }
    }

    // ---- weather location search (open-meteo geocoding) ----
    property var places: []
    Process {
        id: geo
        property string q: ""
        command: ["curl", "-s", "--max-time", "8", "https://geocoding-api.open-meteo.com/v1/search?count=6&language=en&format=json&name=" + encodeURIComponent(q)]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.places = (JSON.parse(text).results ?? []).map(r => ({ name: r.name, where: [r.admin1, r.country].filter(x => x).join(", "), lat: r.latitude, lon: r.longitude })) }
                catch (e) { root.places = [] }
            }
        }
    }

    // ---- layout -----------------------------------------------------------
    Rectangle {
        id: rail
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Theme.px(10) }
        width: Theme.px(170)
        radius: Theme.px(14)
        color: Theme.pitchCard

        Column {
            anchors { fill: parent; margins: Theme.px(10) }
            spacing: Theme.px(2)
            Item {
                width: parent.width; height: Theme.px(44)
                Text { anchors { left: parent.left; leftMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                    text: "Settings"; color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
            }
            Repeater {
                model: root.tabs
                delegate: MouseArea {
                    id: tb
                    required property var modelData
                    required property int index
                    readonly property bool on: Desk.settingsTab === index
                    width: parent.width; height: Theme.px(34)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Desk.settingsTab = index
                    Rectangle {
                        anchors.fill: parent; radius: Theme.px(9)
                        color: tb.on ? Qt.rgba(1, 1, 1, 0.10) : tb.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    Rectangle {   // active marker
                        visible: tb.on
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: Theme.px(3); height: parent.height * 0.5; radius: 2; color: Theme.primary
                    }
                    Row {
                        anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(10)
                        Glyph { text: tb.modelData.glyph; size: Theme.px(12); width: Theme.px(16); color: tb.on ? Theme.primary : Theme.pillDim
                            anchors.verticalCenter: parent.verticalCenter }
                        Text { text: tb.modelData.name; color: tb.on ? Theme.pillText : Theme.pillDim
                            anchors.verticalCenter: parent.verticalCenter
                            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: tb.on ? Font.Bold : Font.Normal } }
                    }
                }
            }
        }
        Text {
            anchors { left: parent.left; bottom: parent.bottom; margins: Theme.px(16) }
            text: "saved as you go\nesc closes"
            color: Theme.pillDim; lineHeight: 1.2
            font { family: Theme.fontMono; pixelSize: Theme.px(9) }
        }
    }

    Flickable {
        id: page
        anchors { left: rail.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: Theme.px(10); leftMargin: Theme.px(14) }
        contentHeight: body.implicitHeight + Theme.px(10)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Behavior on contentY { NumberAnimation { duration: 120 } }

        Column {
            id: body
            width: page.width - Theme.px(6)
            spacing: Theme.px(2)

            Text {
                text: root.tabs[Desk.settingsTab].name
                color: Theme.pillText
                topPadding: Theme.px(6); bottomPadding: Theme.px(4)
                font { family: Theme.fontMono; pixelSize: Theme.px(18); weight: Font.Bold }
            }

            // ---------------- Look ----------------
            Column {
                visible: Desk.settingsTab === 0; width: parent.width; spacing: Theme.px(2)
                Section { text: "Size" }
                Slide { label: "Interface scale"; hint: "Size of everything GLORY draws"; key: "uiScale"; from: 1.0; to: 2.4; step: 0.1; fmt: v => v.toFixed(1) + "×" }
                Section { text: "Motion" }
                Choice { label: "Pause for games"; hint: Desk.gameMode ? "Paused now  ·  " + Desk.gameApp : (Desk.noctaliaGame ? "Noctalia sees " + Desk.gameApp + ", not focused" : "Follows Noctalia's game mode"); key: "gamePause"
                    options: [{ v: "focused", t: "Game focused" }, { v: "noctalia", t: "Any game open" }, { v: "off", t: "Never" }] }
                Choice { label: "Animations"; hint: "Game mode turns them off by itself"; key: "motion"
                    options: [{ v: 1.0, t: "Full" }, { v: 0.5, t: "Calm" }, { v: 0, t: "Off" }] }
                Choice { label: "Colours"; hint: "Noctalia = same palette as the rest of the desktop"; key: "colorSource"
                    options: [{ v: "noctalia", t: "Noctalia" }, { v: "wallpaper", t: "Wallpaper" }] }
                Choice { label: "Window motion"; hint: "Hyprland open / close / workspace animations. Yours = hyprland.lua"; key: "winMotion"
                    options: [{ v: "yours", t: "Yours" }, { v: "glory", t: "Glory" }, { v: "snappy", t: "Snappy" }, { v: "calm", t: "Calm" }, { v: "bouncy", t: "Bouncy" }] }
                Choice { label: "Skin"; hint: "The whole pill's look; colours still come from Noctalia"; key: "skin"
                    options: [{ v: "chill", t: "Chill" }, { v: "liquid", t: "Liquid" }, { v: "glass", t: "Glass" }, { v: "neon", t: "Neon" }, { v: "block", t: "Block" }] }
                Toggle { label: "Edge light"; hint: "Prism rim on windows and the pill; the light follows your cursor"; key: "edgeLight" }
                Toggle { label: "Spotlight rises"; hint: "Lifts off the edge to the middle of the screen"; key: "spotRise" }
                Choice { label: "Volume OSD"; hint: "Dial = glass knob in the middle of the screen"; key: "osdStyle"
                    options: [{ v: "dial", t: "Dial" }, { v: "pill", t: "Pill" }] }
                Toggle { label: "Hover peek"; hint: "Hover the centre pill for a stats marquee"; key: "hoverPeek" }
                Choice { label: "Screen frame"; hint: "A band around the screen, hanging off Noctalia's bar"; key: "frame"
                    options: [{ v: "work", t: "Work" }, { v: "all", t: "All" }, { v: "off", t: "Off" }] }
                Slide { visible: Config.s.frame !== "off"; label: "Frame width"; key: "frameWidth"; from: 3; to: 14; step: 1; fmt: v => Math.round(v) + "" }
                Toggle { label: "Wavy progress"; hint: "Song and timer rings wiggle; the song one moves with the bass"; key: "wavy" }
                Toggle { label: "Liquid morph"; hint: "The pill squashes and springs back when it changes shape"; key: "liquid" }
                Toggle { label: "Lean toward the cursor"; hint: "Hovering makes the pill lean and swell a little"; key: "lean" }
            }

            // ---------------- Pill ----------------
            Column {
                visible: Desk.settingsTab === 1; width: parent.width; spacing: Theme.px(2)
                Section { text: "Monitors" }
                Row2 {
                    label: "Show the pill on"; hint: "Noctalia keeps the top bar either way"
                    Row {
                        spacing: Theme.px(4)
                        Repeater {
                            model: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")
                            delegate: MouseArea {
                                id: mon
                                required property var modelData
                                readonly property bool on: Array.from(Config.s.pillScreens).indexOf(modelData.name) >= 0
                                width: ml.implicitWidth + Theme.px(18); height: Theme.px(26)
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Config.toggleScreen(modelData.name)
                                Rectangle { anchors.fill: parent; radius: height / 2; color: mon.on ? Theme.pillText : Qt.rgba(1, 1, 1, 0.07) }
                                Text { id: ml; anchors.centerIn: parent; text: mon.modelData.name
                                    color: mon.on ? Theme.pitch : Theme.pillText
                                    font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: mon.on ? Font.Bold : Font.Normal } }
                            }
                        }
                    }
                }
                Section { text: "Outline gauge" }
                Toggle { label: "System gauge on the outline"; hint: "Lines around the pill fill with load"; key: "gauge" }
                Toggle { visible: Config.s.gauge; label: "CPU  (outer)"; key: "gaugeCpu" }
                Toggle { visible: Config.s.gauge; label: "VRAM  (middle)"; key: "gaugeVram" }
                Toggle { visible: Config.s.gauge; label: "RAM  (inner)"; key: "gaugeRam" }
                Section { text: "Extras" }
                Toggle { label: "Goo"; hint: "Liquid necks stretch between the pills when the middle one morphs"; key: "goo" }
                Toggle { label: "File shelf"; hint: "Drop files on the middle pill to park them"; key: "shelf" }
                Toggle { label: "Shockwaves"; hint: "Rings leave the pill on hard bass hits"; key: "shockwave" }
                Toggle { label: "Beat glow"; hint: "The pill bumps and flashes on bass hits"; key: "beatGlow" }
                Toggle { label: "Privacy dot"; hint: "Red dot while an app uses the mic, camera or screen"; key: "privacy" }
                Toggle { label: "Splashes"; hint: "Controller or headset connects, output changes, Silent"; key: "splashes" }
                Choice { label: "Holiday mode"; hint: "Snow and a Santa hat in December"; key: "season"
                    options: [{ v: "auto", t: "Auto" }, { v: "on", t: "On" }, { v: "off", t: "Off" }] }
                Section { text: "On-screen display" }
                Toggle { label: "Volume and mic in the pill"; hint: "Noctalia's OSD still shows on DP-2"; key: "osd" }
                Slide { visible: Config.s.osd; label: "Show for"; key: "osdMs"; from: 800; to: 4000; step: 100; fmt: v => (v / 1000).toFixed(1) + " s" }
            }

            // ---------------- Modules ----------------
            Column {
                visible: Desk.settingsTab === 2; width: parent.width; spacing: Theme.px(2)
                Section { text: "Left to right" }
                Toggle { label: "Workspaces"; key: "showWorkspaces" }
                Choice { visible: Config.s.showWorkspaces; label: "   Style"; key: "wsStyle"
                    options: [{ v: "circles", t: "Circles" }, { v: "pacman", t: "Pac-Man" }] }
                Toggle { visible: Config.s.showWorkspaces; label: "   App icons in workspaces"; key: "showAppIcons" }
                Toggle { visible: Config.s.showWorkspaces; label: "   Hover for live previews"; key: "wsPreviews" }
                Toggle { visible: Config.s.showWorkspaces && Config.s.wsStyle === "pacman"; label: "   Ghosts"; hint: "They haunt workspaces with windows and run when Pac-Man comes"; key: "ghosts" }
                Toggle { label: "Volume"; hint: "Scroll to change, click to mute"; key: "showVolume" }
                Toggle { label: "Network"; key: "showNetwork" }
                Toggle { label: "CPU · GPU · VRAM"; hint: "Hover for temps, RAM and weather"; key: "showStats" }
                Toggle { label: "Now playing"; key: "showMedia" }
                Toggle { visible: Config.s.showMedia; label: "   Lyrics in the pill"; hint: "The current line replaces the title while it plays"; key: "lyricsInPill" }
                Toggle { visible: Config.s.showMedia; label: "   Hover for the player"; hint: "Cover, controls and synced lyrics you can click"; key: "glance" }
                Toggle { visible: Config.s.showMedia; label: "   Music wave"; hint: "Listens to your audio output while something plays"; key: "showWave" }
                Toggle { label: "Tray"; key: "showTray" }
                Toggle { label: "Weather"; key: "showWeather" }
                Toggle { label: "Open notes count"; key: "showNotes" }
                Toggle { label: "GitHub streak"; hint: "Flame with your streak; hover for today's commits"; key: "showStreak" }
                Section { text: "Clock" }
                Toggle { label: "Song-progress ring"; key: "showClockRing" }
                Toggle { label: "24-hour time"; key: "clock24" }
                Toggle { label: "Show the date"; key: "showDate" }
            }

            // ---------------- Weather ----------------
            Column {
                visible: Desk.settingsTab === 3; width: parent.width; spacing: Theme.px(2)
                Section { text: "Location" }
                Row2 {
                    label: Config.s.place
                    hint: Config.s.lat.toFixed(2) + ", " + Config.s.lon.toFixed(2) + (Stats.hasWeather ? "  ·  now " + Math.round(Stats.tempF) + Stats.unit + " " + Stats.weatherText(Stats.code).toLowerCase() : "")
                    Row {
                        spacing: Theme.px(6)
                        Field { id: city; placeholder: "search a city"; onAccepted: { geo.q = text; geo.running = true } }
                        Btn { label: "Find"; anchors.verticalCenter: parent.verticalCenter; onClicked: { geo.q = city.text; geo.running = true } }
                    }
                }
                Repeater {
                    model: root.places
                    delegate: MouseArea {
                        id: pl
                        required property var modelData
                        width: body.width; height: Theme.px(36)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Config.s.place = modelData.name; Config.s.lat = modelData.lat; Config.s.lon = modelData.lon; root.places = []; city.text = "" }
                        Rectangle { anchors.fill: parent; radius: Theme.px(9); color: pl.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.03) }
                        Text { anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                            text: pl.modelData.name + "   " + pl.modelData.where; color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                    }
                }
                Section { text: "Units" }
                Choice { label: "Temperature"; key: "fahrenheit"; options: [{ v: true, t: "°F" }, { v: false, t: "°C" }] }
            }

            // ---------------- Spotlight ----------------
            Column {
                visible: Desk.settingsTab === 4; width: parent.width; spacing: Theme.px(2)
                Section { text: "Control Center" }
                Toggle { label: "App volumes + output picker"; key: "mixer" }
                Section { text: "Search" }
                Choice { label: "Look"; hint: "Hex = app results as a honeycomb (arrows move, enter opens)"; key: "spotStyle"
                    options: [{ v: "list", t: "List" }, { v: "hex", t: "Hex" }] }
                Choice { label: "Web search ( ? )"; key: "searchEngine"
                    options: [{ v: "duckduckgo", t: "DuckDuckGo" }, { v: "google", t: "Google" }, { v: "brave", t: "Brave" }, { v: "startpage", t: "Startpage" }] }
                Toggle { label: "Open windows in results"; hint: "Type an app name to jump to its window"; key: "searchWindows" }
                Row2 {
                    label: "Terminal"; hint: "Used by > commands and ! package installs"
                    Field { text: Config.s.terminal; placeholder: "kitty"; onAccepted: Config.s.terminal = text.trim() || "kitty" }
                }
                Section { text: "Prefixes" }
                Repeater {
                    model: [["25m  1h30  1:30", "start a timer   ·   sw = stopwatch"], ["=", "math, units, currency (qalc)"], [":", "emoji, enter copies"],
                            ["!", "pacman packages"], ["#", "your keybinds"], ["?", "web search"], [">", "run in a terminal"]]
                    delegate: Item {
                        required property var modelData
                        width: body.width; height: Theme.px(26)
                        Text { x: Theme.px(10); width: Theme.px(150); text: parent.modelData[0]; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter
                            font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold } }
                        Text { x: Theme.px(170); text: parent.modelData[1]; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
                            font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                    }
                }
            }

            // ---------------- Activities ----------------
            Column {
                visible: Desk.settingsTab === 5; width: parent.width; spacing: Theme.px(2)
                Section { text: "Timers" }
                Toggle { label: "Chime when a timer ends"; key: "timerSound" }
                Row2 {
                    label: "Running"; hint: Timers.items.length ? Timers.items.map(it => it.label + " " + Timers.text(it)).join("   ·   ") : "none"
                    Btn { visible: Timers.items.length > 0; label: "Clear all"; tint: Theme.error; onClicked: Timers.items = [] }
                }
                Section { text: "Breaks" }
                Choice { label: "Remind me after"; hint: "Nonstop use; 3 min away counts as a break. Skipped while gaming or fullscreen"; key: "breakMin"
                    options: [{ v: 0, t: "Off" }, { v: 45, t: "45m" }, { v: 60, t: "1h" }, { v: 90, t: "1h30" }] }
                Section { text: "Ask Claude" }
                Choice { label: "Model"; hint: "Spotlight  @ question  ·  web search on, no file or shell tools"; key: "askModel"
                    options: [{ v: "haiku", t: "Haiku" }, { v: "sonnet", t: "Sonnet" }, { v: "opus", t: "Opus" }] }
                Section { text: "Claude Code approvals" }
                Toggle { label: "Ask in the pill"; hint: "Allow / Deny for Claude Code permission prompts"; key: "approvals" }
                Slide { visible: Config.s.approvals; label: "Time to answer"; hint: "Then Claude asks in its terminal instead"; key: "approvalSeconds"; from: 10; to: 60; step: 5; fmt: v => Math.round(v) + " s" }
                Toggle { visible: Config.s.approvals; label: "Even when a terminal is focused"; hint: "Off: the pill only asks while you're in another app"; key: "approveInTerminal" }
            }

            // ---------------- Wallpaper ----------------
            Column {
                visible: Desk.settingsTab === 6; width: parent.width; spacing: Theme.px(2)
                Section { text: "Transition" }
                Toggle { label: "Outline transition"; hint: "Trace the character first, then fill in. Off = plain fade"; key: "outline" }
                Slide { visible: Config.s.outline; label: "Wait for a new cut-out"; hint: "Uncached wallpapers take ~7 s on the CPU"; key: "outlineWait"; from: 0; to: 20; step: 1; fmt: v => Math.round(v) + " s" }
                Toggle { visible: Config.s.outline; label: "Pre-cut the folder in the background"; hint: "Low priority, every 30 minutes"; key: "outlineWarm" }
                Section { text: "Behind the character" }
                Choice { label: "Depth clock"; hint: "A big clock the character stands in front of"; key: "depthClock"
                    options: [{ v: "tv", t: "TV" }, { v: "all", t: "All" }, { v: "off", t: "Off" }] }
                Choice { label: "Ambient"; hint: "Auto follows the Detroit weather"; key: "ambient"
                    options: [{ v: "auto", t: "Auto" }, { v: "snow", t: "Snow" }, { v: "rain", t: "Rain" }, { v: "dust", t: "Dust" }, { v: "off", t: "Off" }] }
                Toggle { label: "Rim glow"; hint: "A soft glow around the character"; key: "rimGlow" }
                Toggle { label: "Bass pulse"; hint: "The background breathes with the music"; key: "wallPulse" }
                Toggle { label: "Focus blur"; hint: "Blur and dim the wallpaper while windows are open"; key: "focusBlur" }
                Toggle { label: "TV now playing"; hint: "Big cover and lyrics on the TV while music plays"; key: "tvNowPlaying" }
                Section { text: "Rotation" }
                Choice { label: "New wallpaper every"; hint: "Random pick from the library, paused in game mode"; key: "rotateMin"
                    options: [{ v: 0, t: "Off" }, { v: 30, t: "30m" }, { v: 60, t: "1h" }, { v: 180, t: "3h" }] }
                Toggle { label: "Daily Wallhaven"; hint: "One fresh top 4K pick each morning"; key: "dailyWallhaven" }
                Section { text: "Picker" }
                Toggle { label: "Preview on the real screens"; hint: "Off: browsing only previews on the picker's monitor map"; key: "livePreview" }
                Row2 { label: "Open the wallpaper picker"; hint: "SUPER + W"
                    Btn { label: "Open"; onClicked: { root.done(); Desk.pickerOpen = true } } }
            }

            // ---------------- About ----------------
            Column {
                visible: Desk.settingsTab === 7; width: parent.width; spacing: Theme.px(2)
                Section { text: "GLORY" }
                Row2 { label: "Config file"; hint: "~/.config/glory/settings.json"
                    Btn { label: "Open"; onClicked: Quickshell.execDetached(["xdg-open", Config.dir + "/settings.json"]) } }
                Row2 { label: "Reload the shell"; hint: "qs -c glory"
                    Btn { label: "Reload"; onClicked: Quickshell.reload(false) } }
                Row2 { label: "Reset everything"; hint: "Keeps a copy as settings.json.bak"
                    Btn { label: "Reset"; tint: Theme.error; onClicked: Config.resetAll() } }
                Section { text: "Ideas from" }
                Text {
                    width: parent.width; leftPadding: Theme.px(10); wrapMode: Text.WordWrap; color: Theme.pillDim; lineHeight: 1.3
                    font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                    text: "ChillPill-Shell · impasto · eqsh · ArchEclipse · Panacea · end-4 · caelestia · pocket-dots"
                }
            }
        }
    }
}
