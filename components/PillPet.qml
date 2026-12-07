import QtQuick
import qs.core
import qs.services

// Reactive 8x8 pixel-art pet companion for the Center Island pill & desktop widget.
// Supports 10 species; reacts to music & bass kicks, notifications, DND/Focus, weather
// (rain umbrella, snow beanie + flakes, sunny shades), Discord voice calls + mute,
// CPU/GPU heat, screen recording, Steam downloads, break reminders, failed systemd units,
// Night Light, and species-specific quirks (nocturnal owl, rain-loving axolotl, glitchy bot, etc.).
MouseArea {
    id: root
    property color catColor: Theme.primary
    property color eyeColor: Theme.pitchBase
    property color accentColor: Theme.secondary
    property real pxSize: Math.max(2, Math.round(Theme.px(2.4)))
    property string species: ""
    property bool preview: false

    readonly property string activeSpecies: species !== "" ? species : (Config.s.petSpecies || "cat")
    readonly property bool live: !preview && Config.s.petReactions
    readonly property string demo: preview ? "" : (Desk.petDemo || "")

    implicitWidth: 8 * pxSize
    implicitHeight: 8 * pxSize
    hoverEnabled: !preview
    cursorShape: preview ? Qt.ArrowCursor : Qt.PointingHandCursor
    acceptedButtons: preview ? Qt.NoButton : Qt.LeftButton

    // Legend: '#' = body (catColor), 'E' = eye (eyeColor), 'A' = accent (accentColor), ' ' = empty
    readonly property var catalog: ({
        cat: {
            sit:   [" ##  ## ", "########", "#E####E#", "########", "########", " ###### ", "  ####  ", "  ####  "],
            blink: [" ##  ## ", "########", "########", "########", "########", " ###### ", "  ####  ", "  ####  "],
            walkA: [" #     #", "########", "#E######", "########", "########", " ###### ", " # ## # ", "  #  #  "],
            walkB: [" #     #", "########", "#E######", "########", "########", " ###### ", "  ## #  ", "  #   # "],
            sleep: ["        ", " #      ", "########", "########", "########", "########", " ###### ", "       #"],
            alert: [" ##  ## ", "########", "#EE##EE#", "########", "########", " ###### ", "  ####  ", "  ####  "]
        },
        dog: {
            sit:   ["  ####  ", "########", "##E##E##", "#AAAAAA#", "# ##A# #", "  #### A", "  ####  ", "  #  #  "],
            blink: ["  ####  ", "########", "########", "#AAAAAA#", "# ##A# #", "  #### A", "  ####  ", "  #  #  "],
            walkA: ["  ####  ", "########", "##E##E##", "#AAAAAA#", " ######A", " ###### ", " #    # ", " #    # "],
            walkB: ["  ####  ", "########", "##E##E##", "#AAAAAA#", " ###### ", " ######A", "  #  #  ", "  #  #  "],
            sleep: ["        ", "        ", "  ####  ", "########", "#AAAAAA#", "########", " ###### ", "        "],
            alert: [" #    # ", "########", "#EE##EE#", "#AAAAAA#", "  ####A ", "  ####  ", "  #  #  ", "        "]
        },
        fox: {
            sit:   ["##    ##", "########", "#E####E#", "##AAAA##", "  #### A", "  ####AA", "  ####  ", "  #  #  "],
            blink: ["##    ##", "########", "########", "##AAAA##", "  #### A", "  ####AA", "  ####  ", "  #  #  "],
            walkA: ["##    ##", "########", "#E####E#", "##AAAA##", " ######A", " #####AA", " #   #  ", "        "],
            walkB: ["##    ##", "########", "#E####E#", "##AAAA##", " #####AA", " ######A", "  #   # ", "        "],
            sleep: ["        ", "        ", "##    ##", "########", "######AA", "#####AAA", " ###### ", "        "],
            alert: ["##    ##", "########", "#EE##EE#", "##AAAA##", "  ####AA", "  #### A", "  #  #  ", "        "]
        },
        frog: {
            sit:   [" ##  ## ", "#E#  #E#", "########", "#A####A#", "########", " ###### ", " #    # ", "##    ##"],
            blink: [" ##  ## ", "###  ###", "########", "#A####A#", "########", " ###### ", " #    # ", "##    ##"],
            walkA: [" ##  ## ", "#E#  #E#", "########", "#A####A#", " ###### ", " #    # ", "##    ##", "        "],
            walkB: ["        ", " ##  ## ", "#E#  #E#", "########", "#A####A#", "########", " #    # ", "##    ##"],
            sleep: ["        ", "        ", " ##  ## ", "########", "########", "########", " ###### ", "        "],
            alert: [" ##  ## ", "#EE##EE#", "########", "#AA##AA#", "########", " ###### ", " #    # ", "##    ##"]
        },
        ghost: {
            sit:   ["  ####  ", " ###### ", "########", "##E##E##", "########", "########", "########", "# #  # #"],
            blink: ["  ####  ", " ###### ", "########", "########", "########", "########", "########", " # ## # "],
            walkA: ["  ####  ", " ###### ", "########", "##E##E##", "########", "########", "########", "# #  # #"],
            walkB: ["  ####  ", " ###### ", "########", "##E##E##", "########", "########", "########", " # ## # "],
            sleep: ["        ", "  ####  ", " ###### ", "########", "########", "########", " # ## # ", "        "],
            alert: ["  ####  ", " ###### ", "########", "#EE##EE#", "###AA###", "########", "########", "# #  # #"]
        },
        slime: {
            sit:   ["        ", "   ##   ", "  #A##  ", " ###### ", "##E##E##", "########", "########", " ###### "],
            blink: ["        ", "   ##   ", "  #A##  ", " ###### ", "########", "########", "########", " ###### "],
            walkA: ["        ", "        ", "  #A##  ", " ###### ", "##E##E##", "########", "########", "########"],
            walkB: ["   ##   ", "  #A##  ", " ###### ", "##E##E##", "########", " ###### ", "  ####  ", "        "],
            sleep: ["        ", "        ", "        ", "        ", "  #A##  ", " ###### ", "########", "########"],
            alert: ["   ##   ", "  #A##  ", " ###### ", "#EE##EE#", "########", "########", " ###### ", "        "]
        },
        dino: {
            sit:   ["   #####", "   #E###", "   #####", "   ###  ", "# ##### ", "####### ", "  ####  ", "  #  #  "],
            blink: ["   #####", "   #####", "   #####", "   ###  ", "# ##### ", "####### ", "  ####  ", "  #  #  "],
            walkA: ["   #####", "   #E###", "   #####", "   ###A ", "# ##### ", "####### ", "  ####  ", "  #   # "],
            walkB: ["   #####", "   #E###", "   #####", "   ###A ", "# ##### ", "####### ", "  ####  ", " #  #   "],
            sleep: ["        ", "        ", "        ", "   #####", "   #####", "# ######", "########", "        "],
            alert: ["   #####", "   #EE##", "   #####", "   ###AA", "# ##### ", "####### ", "  ####  ", "  #  #  "]
        },
        bot: {
            sit:   ["   AA   ", "   ##   ", "########", "#E####E#", "# #### #", "########", "  ####  ", "  #  #  "],
            blink: ["   AA   ", "   ##   ", "########", "########", "# #### #", "########", "  ####  ", "  #  #  "],
            walkA: ["   AA   ", "   ##   ", "########", "#E####E#", "# #AA# #", "########", "  ####  ", " #    # "],
            walkB: ["   ##   ", "   ##   ", "########", "#E####E#", "# #AA# #", "########", "  ####  ", "  #  #  "],
            sleep: ["        ", "   ##   ", "########", "########", "########", "########", "  ####  ", "        "],
            alert: ["  AAAA  ", "   ##   ", "########", "#EE##EE#", "# #AA# #", "########", "  ####  ", "  #  #  "]
        },
        owl: {
            sit:   [" #    # ", " ###### ", "##E##E##", "###AA###", "########", "########", " ###### ", "  A  A  "],
            blink: [" #    # ", " ###### ", "########", "###AA###", "########", "########", " ###### ", "  A  A  "],
            walkA: [" #    # ", " ###### ", "##E##E##", "###AA###", "########", "# #### #", " ###### ", "  A  A  "],
            walkB: [" #    # ", " ###### ", "##E##E##", "# #AA# #", "########", "########", " ###### ", "  A  A  "],
            sleep: ["        ", " #    # ", " ###### ", "########", "###AA###", "########", " ###### ", "        "],
            alert: ["#      #", " ###### ", "#EE##EE#", "###AA###", "########", "########", " ###### ", "  A  A  "]
        },
        axolotl: {
            sit:   ["A  ##  A", "A######A", " #E##E# ", "A######A", "  ####  ", " ###### ", "  #  #  ", "        "],
            blink: ["A  ##  A", "A######A", " ###### ", "A######A", "  ####  ", " ###### ", "  #  #  ", "        "],
            walkA: ["A  ##  A", "A######A", " #E##E# ", "A######A", " ###### ", "  ####  ", " #    # ", "        "],
            walkB: ["   ##   ", "A######A", "A#E##E#A", " ###### ", " ###### ", "  ####  ", "  #  #  ", "        "],
            sleep: ["        ", "        ", "A  ##  A", "A######A", " ###### ", "A######A", "  ####  ", "        "],
            alert: ["A  ##  A", "A######A", "#EE##EE#", "A######A", "  ####  ", " ###### ", "  #  #  ", "        "]
        }
    })

    readonly property var spec: catalog[activeSpecies] || catalog.cat
    readonly property int topRow: {
        const s = spec.sit
        for (let r = 0; r < s.length; r++)
            if (s[r].trim().length > 0) return r
        return 0
    }
    readonly property int eyeRow: {
        const s = spec.sit
        for (let r = 0; r < s.length; r++)
            if (s[r].indexOf("E") >= 0) return r
        return 2
    }

    readonly property var sequences: ({
        idle:    [spec.sit, spec.sit, spec.sit, spec.blink],
        walk:    [spec.walkA, spec.walkB],
        sleep:   [spec.sleep],
        bop:     [spec.sit, spec.walkA],
        alert:   [spec.alert, spec.sit, spec.alert, spec.sit],
        hot:     [spec.alert, spec.sit],
        stretch: [spec.sit, spec.blink, spec.sit],
        watch:   [spec.sit, spec.sit, spec.walkA, spec.sit]
    })

    // ---- live desktop & system signals ----
    readonly property real maxTemp: Math.max(Stats.cpuTemp || 0, Stats.gpuTemp || 0)
    readonly property bool isHot: live && (demo === "hot"
                                        || maxTemp >= 82
                                        || Stats.cpu >= 0.90
                                        || Stats.gpu >= 0.92)
    readonly property bool isInCall: live && (demo === "call" || demo === "muted" || DiscordCall.inCall)
    readonly property bool isMutedCall: isInCall && (demo === "muted" || Audio.micMuted)
    readonly property bool isRecording: live && (demo === "rec" || Rec.state === "recording")
    readonly property bool isDownloading: live && (demo === "steam" || Steam.active)
    readonly property real downloadFrac: demo === "steam" ? 0.62 : (Steam.frac || 0)
    readonly property bool needsBreak: live && (demo === "break"
                                             || (Config.s.breakMin > 0 && Breaks.activeMin >= Config.s.breakMin && !Breaks.quiet))
    readonly property bool hasSysWarn: live && (demo === "syswarn" || SysHealth.failedUnits > 0)

    readonly property int wxCode: demo === "rain" ? 63
                                : demo === "thunder" ? 95
                                : demo === "snow" ? 73
                                : demo === "sunny" ? 0
                                : (Stats.hasWeather ? Stats.code : -1)
    readonly property bool wxDay: demo === "sunny" ? true
                                : demo === "night" ? false
                                : (Stats.hasWeather ? Stats.isDay : true)
    readonly property bool isThunder: live && wxCode >= 95
    readonly property bool isRain: live && (((wxCode >= 51 && wxCode <= 67) || (wxCode >= 80 && wxCode <= 82) || wxCode >= 95))
    readonly property bool isSnow: live && ((wxCode >= 71 && wxCode <= 77) || (wxCode >= 85 && wxCode <= 86))
    readonly property bool isSunny: live && wxCode === 0 && wxDay
    readonly property bool isNight: live && (demo === "night" || NightLight.active || (Stats.hasWeather && !Stats.isDay))

    // Species quirks
    readonly property bool isOwlNight: activeSpecies === "owl" && isNight
    readonly property bool isAxolotlRain: activeSpecies === "axolotl" && isRain
    readonly property bool nightSleepy: live && (demo === "night" || NightLight.active)
                                     && activeSpecies !== "owl"
                                     && !Media.playing && !isInCall && !isRecording && !isHot && !isDownloading

    // Head/face prop priority: headphones > umbrella (non-axolotl) > Santa hat > snow beanie > sunny shades
    readonly property string activeProp: {
        if (preview) return ""
        if (isInCall) return "headphones"
        if (isRain && !isAxolotlRain) return "umbrella"
        if (Desk.festive && Config.s.petSantaHat) return "santa"
        if (isSnow) return "beanie"
        if (isSunny && catState !== "sleep") return "shades"
        return ""
    }

    property string internalState: "idle"
    property bool happy: false
    readonly property bool sleepy: !preview && (Desk.dnd || Focus.active || nightSleepy)
    readonly property string catState: preview ? "idle"
                                     : happy ? "bop"
                                     : Notifs.unread > 0 ? "alert"
                                     : isHot ? "hot"
                                     : needsBreak ? "stretch"
                                     : sleepy ? "sleep"
                                     : (Media.playing || isAxolotlRain) ? "bop"
                                     : isDownloading ? "watch"
                                     : internalState

    readonly property string statusText: {
        if (preview) return ""
        if (happy) return "Happy!"
        if (Notifs.unread > 0) return Notifs.unread + " unread"
        if (isHot) return maxTemp >= 82 ? "Running hot · " + Math.round(maxTemp) + "°C" : "Heavy load"
        if (isRecording) return "Recording"
        if (isInCall) return isMutedCall ? "In call · muted" : "In a call"
        if (needsBreak) return "Time for a break"
        if (isDownloading) return "Downloading · " + Math.round(downloadFrac * 100) + "%"
        if (isThunder) return isAxolotlRain ? "Loves the storm" : "Stormy outside"
        if (isRain) return isAxolotlRain ? "Loves the rain" : "Rainy outside"
        if (isSnow) return "Snowy · brrr"
        if (hasSysWarn) return (demo === "syswarn" ? 1 : SysHealth.failedUnits) + " failed unit" + ((demo === "syswarn" ? 1 : SysHealth.failedUnits) === 1 ? "" : "s")
        if (sleepy) return Focus.active ? "Focus nap" : Desk.dnd ? "DND nap" : "Cozy night nap"
        if (Media.playing) return "Vibing to music"
        if (isSunny) return "Sunny vibes"
        if (isOwlNight) return "Night owl"
        if (catState === "sleep") return "Napping"
        return ""
    }

    property int frameIdx: 0
    property int fxTick: 0
    property int walkDir: 1
    property real bopY: 0
    property real squish: 0
    property real jitterX: 0

    onClicked: {
        if (preview) return
        happy = true
        heartPop.restart()
        if (activeSpecies === "slime" || activeSpecies === "frog") kickHop.restart()
        happyTimer.restart()
    }
    Timer { id: happyTimer; interval: 1800; onTriggered: root.happy = false }

    // Continuous bounce when bopping to music, rain-loving axolotl, or gentle float for ghost
    SequentialAnimation on bopY {
        running: !root.preview && root.visible && !Desk.gameMode
                 && (root.catState === "bop" || (root.activeSpecies === "ghost" && root.catState !== "sleep"))
        loops: Animation.Infinite
        NumberAnimation {
            to: -Theme.px(root.activeSpecies === "frog" ? 3.5 : root.activeSpecies === "slime" ? 2.6 : 2.2)
            duration: root.activeSpecies === "ghost" ? 900 : 240
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            to: 0
            duration: root.activeSpecies === "ghost" ? 900 : 240
            easing.type: Easing.InOutSine
        }
    }

    // Panting squish when overheating
    SequentialAnimation {
        id: hotPant
        running: !root.preview && root.visible && !Desk.gameMode && root.catState === "hot"
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "squish"; to: root.activeSpecies === "slime" ? 0.16 : 0.09; duration: 190; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "squish"; to: 0; duration: 190; easing.type: Easing.InOutQuad }
    }

    // Slow comfy stretch when break reminder is active
    SequentialAnimation {
        id: breakStretch
        running: !root.preview && root.visible && !Desk.gameMode && root.catState === "stretch"
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "squish"; to: 0.14; duration: 1100; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "squish"; to: -0.06; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "squish"; to: 0; duration: 800; easing.type: Easing.InOutSine }
    }

    // Occasional cold shiver in snow, or pixel glitch on bot when systemd units fail
    Timer {
        interval: root.activeSpecies === "bot" && root.hasSysWarn ? 3400 : 4200
        running: !root.preview && root.visible && !Desk.gameMode
                 && ((root.isSnow && root.catState !== "sleep") || (root.activeSpecies === "bot" && root.hasSysWarn))
        repeat: true
        onTriggered: shiverAnim.restart()
    }
    SequentialAnimation {
        id: shiverAnim
        NumberAnimation { target: root; property: "jitterX"; to: -root.pxSize * 0.5; duration: 45 }
        NumberAnimation { target: root; property: "jitterX"; to: root.pxSize * 0.5; duration: 45 }
        NumberAnimation { target: root; property: "jitterX"; to: -root.pxSize * 0.4; duration: 45 }
        NumberAnimation { target: root; property: "jitterX"; to: 0; duration: 55 }
    }

    Connections {
        target: Wave
        enabled: !root.preview
        function onKick(strength) {
            if (root.visible && !Desk.gameMode && Media.playing && !root.sleepy && !root.isHot) kickHop.restart()
        }
    }
    SequentialAnimation {
        id: kickHop
        ParallelAnimation {
            NumberAnimation { target: root; property: "bopY"; to: -Theme.px(root.activeSpecies === "frog" ? 5 : 4); duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "squish"; to: root.activeSpecies === "slime" ? 0.22 : root.activeSpecies === "frog" ? 0.12 : 0.06; duration: 90; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: root; property: "bopY"; to: 0; duration: 150; easing.type: Easing.InQuad }
            NumberAnimation { target: root; property: "squish"; to: 0; duration: 150; easing.type: Easing.InQuad }
        }
    }

    function repaintAll() {
        canvas.requestPaint()
        propCanvas.requestPaint()
        fxCanvas.requestPaint()
    }

    onCatStateChanged: { bopY = 0; squish = 0; jitterX = 0; frameIdx = 0; repaintAll() }
    onActiveSpeciesChanged: { frameIdx = 0; repaintAll() }
    onActivePropChanged: propCanvas.requestPaint()
    onIsMutedCallChanged: propCanvas.requestPaint()
    onIsDownloadingChanged: propCanvas.requestPaint()
    onDownloadFracChanged: propCanvas.requestPaint()
    onIsHotChanged: repaintAll()
    onIsRecordingChanged: fxCanvas.requestPaint()
    onIsRainChanged: fxCanvas.requestPaint()
    onIsSnowChanged: fxCanvas.requestPaint()
    onNeedsBreakChanged: fxCanvas.requestPaint()
    onHasSysWarnChanged: fxCanvas.requestPaint()
    onCatColorChanged: repaintAll()
    onEyeColorChanged: repaintAll()
    onAccentColorChanged: repaintAll()
    onPxSizeChanged: repaintAll()

    // ---- Base 8x8 pet sprite ----
    Canvas {
        id: canvas
        anchors.fill: parent
        opacity: (!root.preview && root.activeSpecies === "ghost" && root.catState === "sleep") ? 0.55 : 1
        Behavior on opacity { NumberAnimation { duration: 240 } }
        transform: [
            Scale {
                xScale: (root.catState === "walk" ? root.walkDir : 1) * (1 + root.squish)
                yScale: 1 - root.squish * 0.7
                origin.x: canvas.width / 2
                origin.y: canvas.height
            },
            Translate { x: root.jitterX; y: root.bopY }
        ]
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const seq = root.sequences[root.catState]
            if (!seq) return
            const sprite = seq[root.frameIdx % seq.length]
            if (!sprite) return
            const p = root.pxSize
            const bdy = root.catColor.toString()
            const eye = root.eyeColor.toString()
            // Bot antenna flashes red when overheating or when a systemd unit failed
            const botHotAcc = root.activeSpecies === "bot" && (root.isHot || root.hasSysWarn)
                              && (root.fxTick % 2 === 0)
            const acc = botHotAcc ? Theme.error.toString() : root.accentColor.toString()
            for (let row = 0; row < sprite.length; row++) {
                const line = sprite[row]
                for (let col = 0; col < line.length; col++) {
                    const ch = line[col]
                    if (ch === " ") continue
                    ctx.fillStyle = ch === "E" ? eye : ch === "A" ? acc : bdy
                    ctx.fillRect(col * p, row * p, p, p)
                }
            }
        }
    }

    // ---- Pixel props & accessories (12x13 grid mapped with origin at sprite (-2, -4)) ----
    Canvas {
        id: propCanvas
        visible: !root.preview && (root.activeProp !== "" || root.isDownloading)
        x: -2 * root.pxSize
        y: -4 * root.pxSize
        width: 12 * root.pxSize
        height: 13 * root.pxSize
        opacity: canvas.opacity
        transform: [
            Scale {
                xScale: (root.catState === "walk" ? root.walkDir : 1) * (1 + root.squish)
                yScale: 1 - root.squish * 0.7
                origin.x: 6 * root.pxSize
                origin.y: 12 * root.pxSize
            },
            Translate { x: root.jitterX; y: root.bopY }
        ]
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const p = root.pxSize
            function px(col, row, color) {
                ctx.fillStyle = color
                ctx.fillRect((col + 2) * p, (row + 4) * p, p, p)
            }
            function drawGrid(grid, offCol, offRow, palette) {
                for (let r = 0; r < grid.length; r++) {
                    const line = grid[r]
                    for (let c = 0; c < line.length; c++) {
                        const ch = line[c]
                        if (ch === " " || !palette[ch]) continue
                        px(offCol + c, offRow + r, palette[ch])
                    }
                }
            }

            const sleepOff = root.catState === "sleep" ? 2 : 0
            const headTop = root.topRow + sleepOff
            const prop = root.activeProp

            if (prop === "santa") {
                drawGrid([
                    "    WW  ",
                    "   RRW  ",
                    "  RRRR  ",
                    " WWWWWW "
                ], 0, headTop - 3, { R: "#d7263d", W: "#f4f1ec" })
            } else if (prop === "beanie") {
                drawGrid([
                    "   WW   ",
                    "  BBBB  ",
                    " BCCCCB ",
                    " WWWWWW "
                ], 0, headTop - 3, { B: "#60a5fa", C: "#bfdbfe", W: "#f8fafc" })
            } else if (prop === "headphones") {
                const cup = root.isMutedCall ? Theme.error.toString() : "#59d98c"
                const band = "#2b3040"
                const hi = root.isMutedCall ? "#ff9aa2" : "#a7f3d0"
                // Headband arch
                for (let c = 1; c <= 6; c++) px(c, headTop - 1, (c === 3 || c === 4) ? hi : band)
                px(0, headTop, band); px(7, headTop, band)
                // Left & right earcups
                const earTop = Math.min(4, headTop + 1)
                for (let r = earTop; r < earTop + 3; r++) {
                    px(-1, r, r === earTop + 1 ? hi : cup)
                    px(8, r, r === earTop + 1 ? hi : cup)
                }
                // Mic boom + status dot
                px(7, earTop + 3, band)
                px(6, earTop + 3, cup)
            } else if (prop === "umbrella") {
                const dome = "#3b82f6"
                const stripe = "#93c5fd"
                const handle = "#cbd5e1"
                drawGrid([
                    "  DDDDDD  ",
                    " DDSSSSDD ",
                    "DDDDDDDDDD"
                ], -1, headTop - 3, { D: dome, S: stripe })
                for (let r = headTop; r <= Math.min(6, headTop + 4); r++) px(8, r, handle)
                px(7, Math.min(6, headTop + 4), handle)
            } else if (prop === "shades") {
                const er = root.eyeRow
                const frame = "#11131a"
                const glint = "#f8fafc"
                if (root.activeSpecies === "dino") {
                    px(3, er, frame); px(4, er, glint); px(5, er, frame); px(6, er, frame); px(7, er, frame)
                } else {
                    px(1, er, glint); px(2, er, frame)
                    px(3, er, frame); px(4, er, frame)
                    px(5, er, glint); px(6, er, frame)
                }
            }

            // Steam download micro progress bar beneath feet (row 8)
            if (root.isDownloading) {
                const filled = Math.max(1, Math.min(8, Math.round(root.downloadFrac * 8)))
                for (let c = 0; c < 8; c++)
                    px(c, 8, c < filled ? Theme.ok.toString() : "rgba(255,255,255,0.18)")
            }
        }
    }

    // ---- Animated ambient FX (raindrops, lightning, snowflakes, sweat, break steam, REC dot, syswarn) ----
    readonly property bool needsFx: !preview && (isHot || isRain || isSnow || isRecording || needsBreak || hasSysWarn)
    Canvas {
        id: fxCanvas
        visible: root.needsFx
        x: -2 * root.pxSize
        y: -4 * root.pxSize
        width: 12 * root.pxSize
        height: 13 * root.pxSize
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const p = root.pxSize
            const t = root.fxTick
            function px(col, row, color) {
                ctx.fillStyle = color
                ctx.fillRect((col + 2) * p, (row + 4) * p, p, p)
            }

            // Raindrops (+ occasional thunder flash)
            if (root.isRain) {
                const r1 = (t * 2) % 9 - 2
                const r2 = (t * 2 + 4) % 9 - 2
                const r3 = (t * 2 + 7) % 9 - 2
                px(-2, r1, "#7dd3fc"); px(-2, r1 + 1, "#38bdf8")
                px(9, r2, "#7dd3fc");  px(9, r2 + 1, "#38bdf8")
                if (root.isAxolotlRain) {
                    px(0, r3, "#bae6fd")
                    px(7, (r3 + 3) % 8 - 1, "#7dd3fc")
                }
                if (root.isThunder && (t % 11 === 0 || t % 11 === 1)) {
                    px(-1, -3, "#fde047"); px(-2, -2, "#fef08a"); px(-1, -1, "#fde047"); px(-2, 0, "#facc15")
                }
            }

            // Drifting snowflakes
            if (root.isSnow) {
                const s1 = t % 10 - 2
                const s2 = (t + 5) % 10 - 2
                const dx1 = (t % 4 < 2) ? 0 : 1
                const dx2 = (t % 4 < 2) ? 0 : -1
                px(-2 + dx1, s1, "#f8fafc")
                px(9 + dx2, s2, "#e2e8f0")
            }

            // Thermal sweat drop dripping off right cheek
            if (root.isHot) {
                const sy = (t % 4)
                px(8, sy, "#e0f2fe")
                px(8, sy + 1, "#38bdf8")
                px(9, sy + 1, "#0ea5e9")
            }

            // Break reminder: tiny warm mug + rising steam
            if (root.needsBreak && !root.isHot) {
                px(8, 5, "#fbbf24"); px(9, 5, "#f59e0b")
                px(8, 6, "#f59e0b"); px(9, 6, "#d97706")
                const stY = 3 - (t % 2)
                px(8 + (t % 2), stY, "rgba(248,250,252,0.85)")
            }

            // Screen recording: blinking red pixel REC tally light
            if (root.isRecording) {
                const bright = (t % 4) < 3
                if (bright) {
                    px(8, -2, "#ff9aa2"); px(9, -2, "#ff4757")
                    px(8, -1, "#ff4757"); px(9, -1, "#dc2626")
                }
            } else if (root.hasSysWarn && Notifs.unread === 0) {
                // Failed systemd unit indicator (tiny pulsing amber/red wrench spark)
                const c = (t % 2 === 0) ? Theme.warn.toString() : Theme.error.toString()
                px(8, -1, c); px(9, 0, c); px(8, 1, c)
            }
        }
    }

    // Floating heart on click
    Text {
        id: heart
        visible: !root.preview
        text: "♥"
        color: Theme.error
        opacity: 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: -Theme.px(2)
        font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Bold }
        SequentialAnimation {
            id: heartPop
            ParallelAnimation {
                NumberAnimation { target: heart; property: "opacity"; from: 0; to: 1; duration: 180 }
                NumberAnimation { target: heart; property: "y"; from: -Theme.px(1); to: -Theme.px(11); duration: 750; easing.type: Easing.OutCubic }
            }
            NumberAnimation { target: heart; property: "opacity"; to: 0; duration: 240 }
        }
    }

    // Alert "!" or gently bobbing Sleep "z" indicator
    Text {
        id: badge
        property real zFloat: 0
        visible: !root.preview && (root.catState === "alert" || root.catState === "sleep")
        text: root.catState === "alert" ? "!" : "z"
        color: root.catState === "alert" ? Theme.error : Theme.pillDim
        anchors {
            right: parent.right
            top: parent.top
            topMargin: -Theme.px(5) - (root.catState === "sleep" ? zFloat : 0)
            rightMargin: -Theme.px(4)
        }
        font { family: Theme.fontMono; pixelSize: Theme.px(8); weight: Font.Black }
        SequentialAnimation on zFloat {
            running: badge.visible && root.catState === "sleep" && !Desk.gameMode
            loops: Animation.Infinite
            NumberAnimation { to: Theme.px(2.5); duration: 1100; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 1100; easing.type: Easing.InOutSine }
        }
    }

    // Sprite frame ticker
    Timer {
        interval: root.catState === "hot" ? 190
                : root.catState === "bop" ? 260
                : root.catState === "walk" ? 210
                : root.catState === "alert" ? 240
                : root.catState === "stretch" ? 900
                : root.catState === "watch" ? 420
                : root.catState === "sleep" ? 6000 : 520
        running: !root.preview && root.visible && !Desk.gameMode
        repeat: true
        onTriggered: {
            const seq = root.sequences[root.catState]
            root.frameIdx = (root.frameIdx + 1) % (seq ? seq.length : 1)
            canvas.requestPaint()
        }
    }

    // Ambient FX ticker (only runs while an active FX needs animation)
    Timer {
        interval: 260
        running: !root.preview && root.visible && !Desk.gameMode && root.needsFx
        repeat: true
        onTriggered: {
            root.fxTick = (root.fxTick + 1) % 1000
            fxCanvas.requestPaint()
            if (root.activeSpecies === "bot" && (root.isHot || root.hasSysWarn)) canvas.requestPaint()
        }
    }

    // Idle wandering behavior (with species-flavored sleep/activity weights)
    Timer {
        interval: 6500
        running: !root.preview && root.visible && !Desk.gameMode
                 && !Media.playing && !root.sleepy && !root.isHot && !root.needsBreak
                 && !root.isDownloading && !root.isAxolotlRain && Notifs.unread === 0
        repeat: true
        onTriggered: {
            const r = Math.random()
            // Owls nap more during bright daytime and patrol more at night
            const owlDay = root.activeSpecies === "owl" && root.live && Stats.hasWeather && Stats.isDay
            const sleepCut = owlDay ? 0.50 : root.isOwlNight ? 0.96 : 0.80
            const idleCut = owlDay ? 0.30 : 0.45
            if (r < idleCut) root.internalState = "idle"
            else if (r < sleepCut) { root.internalState = "walk"; root.walkDir = Math.random() < 0.5 ? 1 : -1 }
            else root.internalState = "sleep"
        }
    }
}
