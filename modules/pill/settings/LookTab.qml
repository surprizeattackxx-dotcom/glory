import QtQuick
import qs.core
import qs.services

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    SettingGroup {
        title: "Appearance & Scale"
        SettingSlide { label: "Interface scale"; hint: "Size of everything GLORY draws"; key: "uiScale"; from: 1.0; to: 2.4; step: 0.1; fmt: v => v.toFixed(1) + "×" }
        SettingRow {
            label: "Skin"
            hint: "26 skins · pick by vibe: tap a trait, or type one (retro, glass, sharp, light…)"
            Row {
                spacing: Theme.px(6)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (Config.s.skin || "chill").toUpperCase()
                    color: Theme.primary
                    font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold }
                }
                SettingField {
                    id: skinFilter
                    width: Theme.px(130)
                    placeholder: "Name or vibe…"
                    onEscaped: tab.escaped()
                }
                SettingBtn {
                    label: "Surprise me"
                    onClicked: {
                        const pool = skinGrid.skins.filter(k => skinGrid.matches(k))
                        const list = pool.length ? pool : skinGrid.skins
                        Config.s.skin = list[Math.floor(Math.random() * list.length)].v
                    }
                }
            }
        }
        Flow {
            id: skinChips
            width: parent.width
            spacing: Theme.px(6)
            property var on: []
            Repeater {
                model: ["dark", "light", "glossy", "flat", "glow", "glass", "sharp", "round", "techy", "calm", "bold", "retro", "minimal"]
                delegate: MouseArea {
                    id: chip
                    required property string modelData
                    readonly property bool sel: skinChips.on.includes(modelData)
                    width: chipTxt.implicitWidth + Theme.px(16); height: Theme.px(22)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: skinChips.on = sel ? skinChips.on.filter(t => t !== modelData) : skinChips.on.concat([modelData])
                    Rectangle {
                        anchors.fill: parent; radius: height / 2
                        color: chip.sel ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.2)
                             : Theme.wash(chip.containsMouse ? 0.10 : 0.05)
                        border.width: chip.sel ? Theme.px(1.2) : 1
                        border.color: chip.sel ? Theme.primary : Theme.wash(0.1)
                    }
                    Text {
                        id: chipTxt
                        anchors.centerIn: parent
                        text: chip.modelData
                        color: chip.sel ? Theme.primary : Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                    }
                }
            }
        }
        Flickable {
            width: parent.width
            height: Math.min(Theme.px(300), skinGrid.implicitHeight + Theme.px(8))
            contentHeight: skinGrid.implicitHeight + Theme.px(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Grid {
                id: skinGrid
                x: Theme.px(4); y: Theme.px(4)
                width: parent.width - Theme.px(8)
                columns: 4
                columnSpacing: Theme.px(7)
                rowSpacing: Theme.px(7)
                readonly property var skins: [
                    { v: "chill", t: "Chill", sub: "dark matte", tags: "dark flat round calm", bg: "#12131c", brd: "#ffffff18", rad: 12, bw: 1 },
                    { v: "liquid", t: "Liquid", sub: "refraction", tags: "dark glossy round glow glass", bg: "#1d2030", brd: "#ffffff30", rad: 14, bw: 1, fx: "aero" },
                    { v: "aero", t: "Aero", sub: "gloss glass", tags: "glossy round glow glass", bg: "#1d293d", brd: "#ffffff70", rad: 11, bw: 1.2, fx: "aero" },
                    { v: "prism", t: "Prism", sub: "edge light", tags: "dark glow round", bg: "#141522", brd: Theme.primary, rad: 10, bw: 1.4 },
                    { v: "holo", t: "Holo", sub: "sci-fi hud", tags: "dark glow sharp techy", bg: "#0b1120", brd: "#3ad6ff", rad: 4, bw: 1.2, fx: "holo" },
                    { v: "blueprint", t: "Blueprint", sub: "cad grid", tags: "dark flat sharp techy", bg: "#0a1a35", brd: "#73cdff88", rad: 3, bw: 1 },
                    { v: "brutal", t: "Brutal", sub: "sharp 0px", tags: "dark flat sharp bold", bg: "#111218", brd: Theme.primary, rad: 0, bw: 2 },
                    { v: "paper", t: "Paper", sub: "warm ink", tags: "light flat round calm", bg: "#f0ebe0", brd: "#1e1e24cc", rad: 6, bw: 1.4, light: true },
                    { v: "terminal", t: "Terminal", sub: "phosphor crt", tags: "dark glow sharp techy retro", bg: "#00000803", brd: Theme.primary, rad: 3, bw: 1 },
                    { v: "neon", t: "Neon", sub: "hot rim", tags: "dark glow round bold", bg: "#06060b", brd: Theme.primary, rad: 12, bw: 2 },
                    { v: "frost", t: "Frost", sub: "cold glass", tags: "glossy round calm glass", bg: "#3b4a63", brd: "#ffffff50", rad: 11, bw: 1, fx: "aero" },
                    { v: "obsidian", t: "Obsidian", sub: "black glass", tags: "dark glossy round calm", bg: "#030304", brd: "#ffffff10", rad: 12, bw: 1 },
                    { v: "carbon", t: "Carbon", sub: "fibre weave", tags: "dark flat round techy", bg: "#15161b", brd: "#ffffff18", rad: 8, bw: 1 },
                    { v: "ghost", t: "Ghost", sub: "barely there", tags: "dark flat round calm minimal", bg: "#6614151b", brd: "#ffffff00", rad: 12, bw: 0 },
                    { v: "wire", t: "Wire", sub: "outline only", tags: "flat round techy minimal", bg: "#2214151b", brd: Theme.primary, rad: 12, bw: 1.5 },
                    { v: "halftone", t: "Halftone", sub: "comic dots", tags: "light flat round bold retro", bg: "#f6e3a0", brd: "#15151a", rad: 8, bw: 2.4, light: true },
                    { v: "ledger", t: "Ledger", sub: "ruled paper", tags: "light flat sharp calm retro", bg: "#faf5e0", brd: "#2a3a6a99", rad: 5, bw: 1, light: true },
                    { v: "bevel", t: "Bevel", sub: "win95 grey", tags: "light flat sharp retro", bg: "#c0c0c0", brd: "#404040", rad: 0, bw: 1.4, light: true },
                    { v: "hazard", t: "Hazard", sub: "caution tape", tags: "dark flat sharp bold techy", bg: "#14151b", brd: "#f5c400", rad: 2, bw: 2 },
                    { v: "handheld", t: "Handheld", sub: "lcd green", tags: "light flat round retro", bg: "#8bac0f", brd: "#0f380f", rad: 5, bw: 2, light: true },
                    { v: "deco", t: "Deco", sub: "gold frame", tags: "dark flat sharp retro bold", bg: "#101014", brd: "#d4af37", rad: 2, bw: 1.2 },
                    { v: "chalk", t: "Chalk", sub: "blackboard", tags: "dark flat round calm retro", bg: "#1f2924", brd: "#ffffff38", rad: 6, bw: 1 },
                    { v: "aurora", t: "Aurora", sub: "northern lights", tags: "glow round glass calm", bg: "#1c2236", brd: Theme.secondary, rad: 12, bw: 1, fx: "aero" },
                    { v: "candy", t: "Candy", sub: "gummy pastel", tags: "light glossy round bold", bg: "#d5f2ea", brd: "#ffffff", rad: 13, bw: 2.4, light: true },
                    { v: "pixel", t: "Pixel", sub: "8-bit", tags: "dark flat sharp retro bold", bg: "#14151b", brd: Theme.primary, rad: 0, bw: 2.6 },
                    { v: "vapor", t: "Vapor", sub: "synthwave", tags: "glow round retro glass", bg: "#2a1d3f", brd: Theme.tertiary, rad: 12, bw: 1, fx: "aero" }
                ]
                // every selected trait must match; typed text matches name, subtitle or any trait
                function matches(k) {
                    const t = k.tags.split(" ")
                    if (!skinChips.on.every(x => t.includes(x))) return false
                    const q = skinFilter.text.trim().toLowerCase()
                    return !q || (k.t + " " + k.sub + " " + k.tags).toLowerCase().includes(q)
                }
                Repeater {
                    model: skinGrid.skins
                    delegate: MouseArea {
                        id: sk
                        required property var modelData
                        readonly property bool active: (Config.s.skin || "chill") === modelData.v
                        width: Math.floor((skinGrid.width - Theme.px(21)) / 4)
                        height: Theme.px(64)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.s.skin = modelData.v
                        opacity: skinGrid.matches(modelData) || active ? 1 : 0.25
                        Behavior on opacity { NumberAnimation { duration: 140 } }

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.px(10)
                            color: sk.active ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.14)
                                 : Theme.wash(sk.containsMouse ? 0.08 : 0.04)
                            border.width: sk.active ? Theme.px(1.5) : 1
                            border.color: sk.active ? Theme.primary : Theme.wash(0.08)
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        Column {
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.px(8) }
                            spacing: Theme.px(5)

                            // Mini visual skin pill preview
                            Rectangle {
                                width: parent.width; height: Theme.px(22)
                                radius: Math.min(height / 2, Theme.px(sk.modelData.rad))
                                color: sk.modelData.bg
                                border.width: sk.modelData.bw
                                border.color: sk.modelData.brd
                                clip: true

                                // Aero / Liquid top gloss
                                Rectangle {
                                    visible: sk.modelData.fx === "aero"
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
                                    height: parent.height * 0.5; radius: Math.max(0, parent.radius - 1)
                                    gradient: Gradient {
                                        GradientStop { position: 0; color: Theme.wash(0.36) }
                                        GradientStop { position: 1; color: "transparent" }
                                    }
                                }
                                // Mini mock pill dots inside preview
                                Row {
                                    anchors.centerIn: parent; spacing: Theme.px(4)
                                    Rectangle { width: Theme.px(12); height: Theme.px(4); radius: 2; color: sk.modelData.light ? "#141418" : Theme.primary }
                                    Rectangle { width: Theme.px(22); height: Theme.px(4); radius: 2; color: sk.modelData.light ? "#55555e" : Theme.wash(0.45) }
                                    Rectangle { width: Theme.px(8); height: Theme.px(4); radius: 2; color: sk.modelData.light ? "#777780" : Theme.wash(0.25) }
                                }
                            }

                            Row {
                                width: parent.width
                                Text {
                                    text: sk.modelData.t
                                    color: sk.active ? Theme.primary : Theme.pillText
                                    font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: sk.active ? Font.Bold : Font.Medium }
                                }
                                Item { width: Math.max(2, parent.width - skNameW.width - skSub.implicitWidth); height: 1 }
                                Text { id: skNameW; visible: false; text: sk.modelData.t; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: sk.active ? Font.Bold : Font.Medium } }
                                Text {
                                    id: skSub
                                    text: sk.modelData.sub
                                    color: Theme.pillDim
                                    font { family: Theme.fontMono; pixelSize: Theme.px(8.5) }
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                }
            }
        }
        SettingToggle { label: "Edge light"; hint: "Prism rim on windows and the pill; the light follows your cursor"; key: "edgeLight" }
        SettingChoice { label: "Window motion"; hint: "Hyprland open / close / workspace animations. Yours = hyprland.lua"; key: "winMotion"
            options: [{ v: "yours", t: "Yours" }, { v: "glory", t: "Glory" }, { v: "snappy", t: "Snappy" }, { v: "calm", t: "Calm" }, { v: "bouncy", t: "Bouncy" }] }
    }

    SettingGroup {
        title: "Colour & Palettes"
        SettingChoice { label: "Colours"; hint: "Palette = pick a colour scheme below · Wallpaper = match your wallpaper"; key: "colorSource"
            options: [{ v: "noctalia", t: "Palette" }, { v: "wallpaper", t: "Wallpaper" }] }
        SettingRow {
            visible: Config.s.colorSource !== "wallpaper"
            label: "Active palette"; hint: ThemeSync.palettes.length + " schemes · search a name, a colour (blue, teal…) or a #hex"
            Row {
                spacing: Theme.px(6)
                SettingField {
                    id: palFilter
                    width: Theme.px(150)
                    placeholder: "Name, colour or #hex…"
                    onEscaped: tab.escaped()
                }
                SettingBtn {
                    visible: Wall.current?.kind === "image"
                    label: "From Wall"
                    onClicked: ThemeSync.extractFromWallpaper(Wall.current?.path ?? "")
                }
            }
        }
        Row {
            id: palChips
            visible: Config.s.colorSource !== "wallpaper"
            property string fam: ""
            spacing: Theme.px(6)
            Repeater {
                model: [
                    { f: "red", c: "#ef5350" }, { f: "orange", c: "#ff9a3d" }, { f: "yellow", c: "#f5d547" },
                    { f: "green", c: "#66d17a" }, { f: "teal", c: "#2ec4b6" }, { f: "blue", c: "#5b9bff" },
                    { f: "purple", c: "#a77bff" }, { f: "pink", c: "#ff7ab8" }, { f: "gray", c: "#9aa0a6" }
                ]
                delegate: MouseArea {
                    required property var modelData
                    readonly property bool on: palChips.fam === modelData.f
                    width: Theme.px(22); height: Theme.px(22)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: palChips.fam = on ? "" : modelData.f
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.on ? Theme.px(20) : Theme.px(16); height: width; radius: width / 2
                        color: modelData.c
                        border.width: parent.on ? Theme.px(2) : 1
                        border.color: parent.on ? Theme.pillText : Theme.wash(0.2)
                        opacity: parent.on || parent.containsMouse || palChips.fam === "" ? 1 : 0.45
                        Behavior on width { NumberAnimation { duration: 100 } }
                    }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: palChips.fam === "" ? "colour filter" : palChips.fam + " · click again to clear"
                color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
            }
        }
        Flickable {
            visible: Config.s.colorSource !== "wallpaper"
            width: parent.width
            height: Theme.px(300)
            contentHeight: palGrid.implicitHeight + Theme.px(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Grid {
                id: palGrid
                x: Theme.px(4); y: Theme.px(4)
                width: parent.width - Theme.px(8)
                columns: 3
                columnSpacing: Theme.px(8)
                rowSpacing: Theme.px(8)
                readonly property string q: palFilter.text.trim().toLowerCase()
                readonly property string fam: palChips.fam
                readonly property var aliases: ({ cyan: "teal", aqua: "teal", turquoise: "teal", violet: "purple", magenta: "pink", grey: "gray", white: "gray", black: "gray", brown: "orange", gold: "yellow" })
                function famOf(hex) {
                    const c = Qt.color(hex)
                    if (c.hslSaturation < 0.14 || c.hslLightness < 0.06) return "gray"
                    const h = c.hslHue * 360
                    return h < 15 || h >= 345 ? "red" : h < 45 ? "orange" : h < 70 ? "yellow" : h < 160 ? "green"
                         : h < 195 ? "teal" : h < 255 ? "blue" : h < 295 ? "purple" : "pink"
                }
                function dist(a, b) {
                    const x = Qt.color(a), y = Qt.color(b)
                    return Math.hypot(x.r - y.r, x.g - y.g, x.b - y.b)
                }
                // rank 0 = primary is that colour, 1 = a secondary/tertiary accent is; -1 = no
                function rank(p, f) {
                    if (famOf(p.swatches[2]) === f) return 0
                    if (famOf(p.swatches[3]) === f || famOf(p.swatches[4]) === f) return 1
                    return -1
                }
                readonly property var shown: {
                    let list = ThemeSync.palettes
                    let f = fam
                    let hex = /^#?[0-9a-f]{6}$/.test(q) ? (q[0] === "#" ? q : "#" + q) : ""
                    const word = aliases[q] || q
                    const qFam = ["red", "orange", "yellow", "green", "teal", "blue", "purple", "pink", "gray"].includes(word) ? word : ""
                    if (!f && qFam) f = qFam
                    if (hex) {
                        const key = p => Math.min(dist(hex, p.swatches[2]), dist(hex, p.swatches[3]), dist(hex, p.swatches[4]))
                        return list.map(p => ({ p: p, d: key(p) })).sort((a, b) => a.d - b.d).map(o => o.p)
                    }
                    if (f) {
                        const ranked = list.map(p => ({ p: p, r: rank(p, f) })).filter(o => o.r >= 0)
                        const out = ranked.sort((a, b) => a.r - b.r).map(o => o.p)
                        return (q && !qFam) ? out.filter(p => p.name.toLowerCase().includes(q)) : out
                    }
                    if (!q) return list
                    return list.filter(p => p.name.toLowerCase().includes(q))
                }
                Repeater {
                    model: palGrid.shown
                    delegate: MouseArea {
                        id: sw
                        required property var modelData
                        readonly property bool active: Config.s.paletteName.toLowerCase() === modelData.name.toLowerCase()
                        width: Math.floor((palGrid.width - Theme.px(16)) / 3)
                        height: Theme.px(56)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ThemeSync.selectPalette(modelData.name)
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.px(10)
                            color: sw.active ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.14)
                                 : Theme.wash(sw.containsMouse ? 0.08 : 0.04)
                            border.width: sw.active ? Theme.px(1.5) : 1
                            border.color: sw.active ? Theme.primary : Theme.wash(0.08)
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                        Column {
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.px(10) }
                            spacing: Theme.px(6)
                            Row {
                                spacing: Theme.px(4)
                                Repeater {
                                    model: sw.modelData.swatches
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: Theme.px(14); height: Theme.px(14)
                                        radius: width / 2
                                        color: modelData
                                        border.width: 1; border.color: Theme.wash(0.18)
                                    }
                                }
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sw.modelData.name
                                color: sw.active ? Theme.primary : Theme.pillText
                                font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: sw.active ? Font.Bold : Font.Normal }
                            }
                        }
                    }
                }
            }
        }
    }

    SettingGroup {
        title: "Motion & Pill Feel"
        SettingChoice { label: "Animations"; hint: "Game mode turns them off by itself"; key: "motion"
            options: [{ v: 1.0, t: "Full" }, { v: 0.5, t: "Calm" }, { v: 0, t: "Off" }] }
        SettingChoice {
            label: "Pause for games"
            hint: Desk.gameMode ? "Paused now" + ((Desk.gameApp || Desk.standaloneGameApp) ? "  ·  " + (Desk.gameApp || Desk.standaloneGameApp) : "")
                : (Desk.noctaliaGame ? "Noctalia sees " + Desk.gameApp + ", not focused" : Desk.hasNoctalia ? "Follows Noctalia's game mode" : "Detects Steam/gamescope windows")
            key: "gamePause"
            options: [{ v: "focused", t: "Game focused" }, { v: "noctalia", t: "Any game open" }, { v: "off", t: "Never" }]
        }
        SettingToggle { label: "Liquid morph"; hint: "The pill squashes and springs back when it changes shape"; key: "liquid" }
        SettingToggle { label: "Lean toward the cursor"; hint: "Hovering makes the pill lean and swell a little"; key: "lean" }
        SettingToggle { label: "Wavy progress"; hint: "Song and timer rings wiggle; the song one moves with the bass"; key: "wavy" }
        SettingChoice { label: "Volume OSD"; hint: "Dial = glass knob in the middle of the screen"; key: "osdStyle"
            options: [{ v: "dial", t: "Dial" }, { v: "pill", t: "Pill" }] }
    }

    SettingGroup {
        title: "Settings panel"
        SettingToggle { label: "Solid background"; hint: "A firm backing behind Settings so text is readable over glass skins and busy windows"; key: "settingsSolid" }
    }

    SettingGroup {
        title: "Screen Frame"
        SettingChoice { label: "Screen frame"; hint: "A band around the screen, hanging off Noctalia's bar"; key: "frame"
            options: [{ v: "work", t: "Work" }, { v: "all", t: "All" }, { v: "off", t: "Off" }] }
        SettingSlide { visible: Config.s.frame !== "off"; label: "Frame width"; key: "frameWidth"; from: 3; to: 14; step: 1; fmt: v => Math.round(v) + "" }
        SettingSlide { visible: Config.s.frame !== "off"; label: "Frame opacity"; key: "frameOpacity"; from: 0.2; to: 1.0; step: 0.04; fmt: v => Math.round(v * 100) + "%" }
    }

    SettingGroup {
        title: "Lock Screen"
        SettingToggle { label: "Lock before sleep"; hint: "The screen locks when the machine suspends or closes the lid"; key: "lockOnSuspend" }
        SettingSlide { label: "Screensaver after"; hint: "Stars, ASCII art and a drifting clock once you have been idle this long (not while video, a call or caffeine holds the screen awake). Any key or mouse move ends it"; key: "screensaverMin"; from: 0; to: 60; step: 1; fmt: v => v < 1 ? "Off" : Math.round(v) + " min" }
        SettingChoice { label: "Screensaver style"; hint: "Stars, ASCII art, or both together"; key: "screensaverStyle"
            options: [{ v: "both", t: "Stars + art" }, { v: "art", t: "ASCII art" }, { v: "stars", t: "Stars" }] }
        SettingChoice { label: "ASCII scene"; hint: "Mix changes scene every few minutes. Full-screen: rain, life, aurora. Drifting: donut, fish, fire, cat, cup, glory"; key: "screensaverScene"
            visible: Config.s.screensaverStyle !== "stars"
            options: [{ v: "mix", t: "Mix" }, { v: "donut", t: "Donut" }, { v: "rain", t: "Rain" }, { v: "life", t: "Life" }, { v: "aurora", t: "Aurora" }, { v: "fish", t: "Fish tank" }, { v: "fire", t: "Campfire" }, { v: "cat", t: "Cat" }, { v: "cup", t: "Coffee" }, { v: "glory", t: "GLORY" }] }
        SettingToggle { label: "Not while sound plays"; hint: "Keeps the screensaver away while a video or music is actually playing, even if the app never told the desktop"; key: "screensaverSkipAudio" }
        SettingSlide { label: "Lock when idle"; hint: "Counts only when nothing holds the screen awake (music or video does)"; key: "lockIdleMin"; from: 0; to: 60; step: 1; fmt: v => v < 1 ? "Off" : Math.round(v) + " min" }
    }
}
