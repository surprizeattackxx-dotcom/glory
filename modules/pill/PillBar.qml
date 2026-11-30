import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Collapsed pill contents, ChillPill-style plain modules with small glyphs:
// workspaces (with their apps) · volume · network · stats · media + wave · tray · weather · clock ring
Row {
    id: root
    required property string screenName
    // which island this row is: left (workspaces) · center (song, timer, clock; morphs) · right (system)
    property string part: "center"
    readonly property bool isL: part === "left"
    readonly property bool isC: part === "center"
    readonly property bool isR: part === "right"
    // the pill window shows a hover card for the stats module
    signal statsHover(bool on, Item anchor)
    signal wsHover(var ws, Item anchor)
    spacing: Theme.px(16)

    component Mod: Row {
        property alias glyph: g.text
        property alias label: t.text
        property color tint: Theme.pillText
        property color textTint: Theme.pillText
        spacing: Theme.px(6)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Glyph { id: g; size: Theme.px(12); color: parent.tint; anchors.verticalCenter: parent.verticalCenter }
        Text { id: t; color: parent.textTint; font { family: Theme.fontMono; pixelSize: Theme.px(12) }
            anchors.verticalCenter: parent.verticalCenter }
    }

    // ---- workspaces: number + the apps open in it ---------------------------
    // ---- privacy: red dot while something uses the mic / camera / screen ----
    MouseArea {
        id: priv
        visible: root.isL && Config.s.privacy && Privacy.any
        width: privRow.implicitWidth + Theme.px(14); height: Theme.px(22)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.16) }
        Row {
            id: privRow
            anchors.centerIn: parent
            spacing: Theme.px(5)
            Rectangle {
                width: Theme.px(7); height: width; radius: width / 2; color: Theme.error
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity { running: priv.visible; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700 }
                    NumberAnimation { to: 1; duration: 700 } }
            }
            Glyph { visible: Privacy.mic; text: "\uf130"; size: Theme.px(10); color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
            Glyph { visible: Privacy.video; text: "\uf03d"; size: Theme.px(10); color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
            Text {
                visible: priv.containsMouse
                anchors.verticalCenter: parent.verticalCenter
                text: Privacy.summary; color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(10) }
            }
        }
    }

    PacmanWorkspaces {
        visible: root.isL && Config.s.showWorkspaces && Config.s.wsStyle === "pacman"
        anchors.verticalCenter: parent.verticalCenter
        screenName: root.screenName
    }

    Row {
        visible: root.isL && Config.s.showWorkspaces && Config.s.wsStyle !== "pacman"
        spacing: Theme.px(6)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: Hyprland.workspaces
            delegate: MouseArea {
                id: ws
                required property var modelData
                readonly property bool mine: modelData.id > 0 && modelData.monitor?.name === root.screenName
                readonly property bool on: modelData.active
                readonly property var wins: modelData.toplevels.values
                readonly property int shown: Math.min(wins.length, 3)
                visible: mine
                width: mine ? Math.max(Theme.px(22), wsRow.implicitWidth + Theme.px(12)) : 0
                height: Theme.px(22)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modelData.activate()
                onContainsMouseChanged: root.wsHover(containsMouse ? modelData : null, ws)
                Behavior on width { NumberAnimation { duration: 140 } }
                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    color: ws.on ? Theme.pillText : Qt.rgba(1, 1, 1, ws.containsMouse ? 0.16 : 0.09)
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }
                Row {
                    id: wsRow
                    anchors.centerIn: parent
                    spacing: Theme.px(4)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        // workspaces 11-15 / 21-25 live on other monitors: show the last digit
                        text: ws.modelData.id % 10 === 0 ? 10 : ws.modelData.id % 10
                        color: ws.on ? Theme.pitch : Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold }
                    }
                    Repeater {
                        model: Config.s.showAppIcons ? ws.wins.slice(0, ws.shown) : []
                        delegate: IconImage {
                            required property var modelData
                            readonly property string appId: modelData.wayland?.appId ?? modelData.lastIpcObject?.class ?? ""
                            readonly property var entry: appId ? DesktopEntries.heuristicLookup(appId) : null
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: Theme.px(14)
                            source: Quickshell.iconPath(entry?.icon ?? appId.toLowerCase(), "application-x-executable")
                        }
                    }
                    Text {
                        visible: Config.s.showAppIcons && ws.wins.length > 3
                        anchors.verticalCenter: parent.verticalCenter
                        text: "+" + (ws.wins.length - 3)
                        color: ws.on ? Theme.pitch : Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(9) }
                    }
                }
            }
        }
    }

    // ---- volume ----
    MouseArea {
        visible: root.isR && Config.s.showVolume
        width: vol.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: Audio.toggleMute()
        onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.03 : -0.03)
        Mod { id: vol; glyph: Audio.glyph; label: Audio.muted ? "muted" : Math.round(Audio.volume * 100) + "%"
            tint: Audio.muted ? Theme.error : Theme.pillText }
    }

    Mod {
        visible: root.isR && Config.s.showNetwork
        glyph: Net.glyph; tint: Theme.primary
        // show live speed while something is downloading
        label: Stats.down > 150 * 1024 ? "↓ " + Stats.fmtRate(Stats.down) : Net.label
    }

    // ---- system: cpu · gpu · vram (hover for the full card) ----
    MouseArea {
        id: statsArea
        visible: root.isR && Config.s.showStats
        width: statsRow.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        onContainsMouseChanged: root.statsHover(containsMouse, statsArea)
        function heat(t) { return t >= 85 ? Theme.error : t >= 72 ? Theme.warn : Theme.pillText }
        Row {
            id: statsRow
            spacing: Theme.px(12)
            anchors.verticalCenter: parent.verticalCenter
            Mod { glyph: "\uf2db"; label: Math.round(Stats.cpu * 100) + "%"; textTint: statsArea.heat(Stats.cpuTemp) }
            Mod { glyph: "\uf26c"; label: Math.round(Stats.gpu * 100) + "%"; textTint: statsArea.heat(Stats.gpuTemp) }
            Mod {
                glyph: String.fromCodePoint(0xf035b)   // md-memory
                label: (Stats.vramUsed / 1024).toFixed(1) + "G"
                tint: Stats.vram >= 0.9 ? Theme.error : Stats.vram >= 0.75 ? Theme.warn : Theme.pillText
                textTint: tint
            }
        }
    }

    // ---- media + wave ----
    MouseArea {
        visible: root.isC && Media.active && Config.s.showMedia
        width: visible ? mediaRow.implicitWidth : 0; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: Media.toggle()
        onContainsMouseChanged: if (containsMouse && Config.s.glance) glanceDelay.restart(); else glanceDelay.stop()
        Timer { id: glanceDelay; interval: 450; onTriggered: Island.glance(root.screenName, true) }
        Binding { when: root.isC; target: Wave; property: "wanted"; value: Config.s.showMedia && Config.s.showWave }
        Row {
            id: mediaRow
            spacing: Theme.px(8)
            anchors.verticalCenter: parent.verticalCenter
            // the wave: mirrored bars around the middle line, flat when paused
            Row {
                visible: Config.s.showWave
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(2)
                Repeater {
                    model: Wave.bars
                    delegate: Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.px(2.5)
                        height: Math.max(Theme.px(2.5), Theme.px(18) * (Media.playing ? Wave.levels[index] : 0))
                        radius: width / 2
                        color: Theme.primary
                        opacity: 0.55 + 0.45 * (Wave.levels[index] ?? 0)
                        Behavior on height { NumberAnimation { duration: 60 } }
                    }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(12) }
                readonly property bool sing: Config.s.lyricsInPill && Media.playing && Lyrics.line !== ""
                text: {
                    const s = sing ? "♪ " + Lyrics.line : Media.title + (Media.artist ? " · " + Media.artist : "")
                    return s.length > 34 ? s.slice(0, 33) + "…" : s
                }
                // slide the new lyric line in
                onTextChanged: if (sing) lyricIn.restart()
                NumberAnimation on opacity { id: lyricIn; from: 0.2; to: 1; duration: 260; running: false }
            }
        }
    }

    // ---- tray ----
    Row {
        visible: root.isR && Config.s.showTray && SystemTray.items.values.length > 0
        spacing: Theme.px(8)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: SystemTray.items
            delegate: MouseArea {
                id: ti
                required property var modelData
                width: Theme.px(16); height: Theme.px(16)
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    if (m.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate()
                    else if (modelData.hasMenu) modelData.display(QsWindow.window, ti.mapToItem(null, 0, 0).x, ti.mapToItem(null, 0, 0).y - Theme.px(8))
                }
                IconImage { anchors.fill: parent; source: ti.modelData.icon }
            }
        }
    }

    // ---- live activity (first timer / stopwatch; the 2nd splits into a bubble) ----
    ActivityChip {
        visible: root.isC && Timers.items.length > 0
        anchors.verticalCenter: parent.verticalCenter
        item: Timers.items.length > 0 ? Timers.items[0] : ({ kind: "timer", paused: true, left: 0, total: 1 })
    }

    // ---- weather ----
    Mod {
        visible: root.isR && Config.s.showWeather && Stats.hasWeather
        glyph: Stats.weatherIcon
        tint: Theme.primary
        label: Math.round(Stats.tempF) + "°"
    }

    // ---- GitHub streak: a flame with the day count (from the Pokemon sync) ----
    MouseArea {
        id: streak
        visible: root.isR && Config.s.showStreak && Poke.trainer.login !== ""
        readonly property int days: Poke.trainer.streak ?? 0
        readonly property int today: Poke.trainer.today ?? 0
        readonly property bool hot: days > 0 || today > 0
        width: streakRow.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        Row {
            id: streakRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(5)
            Glyph {
                id: flame
                text: "\uf06d"; size: Theme.px(12)
                color: streak.hot ? "#ff8a3d" : Theme.pillDim
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on scale {
                    running: streak.hot && streak.visible && Motion.scale > 0; loops: Animation.Infinite
                    NumberAnimation { to: 1.18; duration: 420; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.94; duration: 380; easing.type: Easing.InOutSine }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: streak.containsMouse ? (streak.days + "d streak · " + streak.today + " today") : String(streak.days)
                color: streak.hot ? Theme.pillText : Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(12) }
            }
        }
    }

    // ---- clock, with a ring that fills as the song plays ----
    Row {
        visible: root.isC
        spacing: Theme.px(7)
        anchors.verticalCenter: parent.verticalCenter
        Item {
            id: ring
            visible: Config.s.showClockRing
            width: Theme.px(16); height: width
            anchors.verticalCenter: parent.verticalCenter
            readonly property real frac: Media.active && Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {           // track
                    strokeColor: Qt.rgba(1, 1, 1, 0.14); strokeWidth: Theme.px(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1.5); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                }
                ShapePath {           // progress, from 12 o'clock
                    strokeColor: Theme.primary; strokeWidth: Theme.px(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1.5); radiusY: radiusX; startAngle: -90; sweepAngle: 360 * ring.frac }
                }
            }
            // hands of a tiny clock inside the ring
            Rectangle { width: Theme.px(1.5); height: Theme.px(4); radius: 1; color: Theme.pillText; x: ring.width / 2 - width / 2; y: ring.height / 2 - height
                transform: Rotation { origin.x: Theme.px(0.75); origin.y: Theme.px(4); angle: (clk.date.getHours() % 12 + clk.date.getMinutes() / 60) * 30 } }
            Rectangle { width: Theme.px(1.5); height: Theme.px(5.5); radius: 1; color: Theme.pillDim; x: ring.width / 2 - width / 2; y: ring.height / 2 - height
                transform: Rotation { origin.x: Theme.px(0.75); origin.y: Theme.px(5.5); angle: clk.date.getMinutes() * 6 } }
        }
        SystemClock { id: clk; precision: SystemClock.Minutes }
        FlipText {
            anchors.verticalCenter: parent.verticalCenter
            text: (Config.s.showDate ? Qt.formatDate(clk.date, "ddd d") + "  " : "") + Qt.formatTime(clk.date, Config.s.clock24 ? "HH:mm" : "h:mm AP")
            color: Theme.pillText
            font.family: Theme.fontMono; font.pixelSize: Theme.px(12); font.weight: Font.Medium
        }
    }
}
