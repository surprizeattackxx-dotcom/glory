import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.core
import qs.components
import qs.services

// Center pill island: page 0 (media + wave/lyrics, timers, rec, Steam, shelf, clock) · page 1 (today) · page 2 (system bars).
Row {
    id: root
    property string screenName: ""
    property int page: 0
    readonly property bool isC0: page === 0
    spacing: Theme.px(16)

    // ---- pixel pet buddy ----
    PillPet {
        visible: root.isC0 && Config.s.showPet
        anchors.verticalCenter: parent.verticalCenter
    }

    // ---- Discord voice call chip ----
    MouseArea {
        id: dcChip
        visible: root.isC0 && Config.s.showDiscordCall && DiscordCall.inCall
        width: visible ? dcRow.implicitWidth + Theme.px(16) : 0
        height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            if (m.button === Qt.RightButton) DiscordCall.focusDiscord()
            else Audio.toggleMic()
        }
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: Audio.micMuted
                ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, dcChip.containsMouse ? 0.28 : 0.18)
                : Qt.rgba(0.35, 0.85, 0.55, dcChip.containsMouse ? 0.26 : 0.16)
            border.width: 1
            border.color: Audio.micMuted ? Theme.error : "#59d98c"
        }
        Row {
            id: dcRow
            anchors.centerIn: parent
            spacing: Theme.px(6)
            Rectangle {
                width: Theme.px(6); height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: Audio.micMuted ? Theme.error : "#59d98c"
                SequentialAnimation on opacity {
                    running: dcChip.visible && !Desk.gameMode
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700 }
                    NumberAnimation { to: 1.0; duration: 700 }
                }
            }
            Glyph {
                text: Audio.micMuted ? "\uf131" : "\uf130"
                size: Theme.px(11)
                color: Audio.micMuted ? Theme.error : "#59d98c"
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: DiscordCall.elapsedText
                color: Theme.pillText
                anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold }
            }
        }
    }

    // ---- media + wave ----
    MouseArea {
        visible: root.isC0 && Media.active && Config.s.showMedia
        width: visible ? mediaRow.implicitWidth : 0; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: Media.toggle()
        onContainsMouseChanged: if (containsMouse && Config.s.glance) glanceDelay.restart(); else glanceDelay.stop()
        Timer { id: glanceDelay; interval: 450; onTriggered: Island.glance(root.screenName, true) }
        Binding { target: Wave; property: "wanted"; value: Config.s.showMedia && Config.s.showWave }
        Row {
            id: mediaRow
            spacing: Theme.px(8)
            anchors.verticalCenter: parent.verticalCenter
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
                onTextChanged: if (sing) lyricIn.restart()
                NumberAnimation on opacity { id: lyricIn; from: 0.2; to: 1; duration: 260; running: false }
            }
        }
    }

    // ---- live activity ----
    ActivityChip {
        visible: root.isC0 && Timers.items.length > 0
        anchors.verticalCenter: parent.verticalCenter
        item: Timers.items.length > 0 ? Timers.items[0] : ({ kind: "timer", paused: true, left: 0, total: 1 })
    }

    // ---- screen recording ----
    RecChip {
        visible: root.isC0 && Rec.busy
        anchors.verticalCenter: parent.verticalCenter
    }

    // ---- coding agents ----
    AgentChip {
        visible: root.isC0 && Agents.active && !Desk.gameMode
        anchors.verticalCenter: parent.verticalCenter
    }

    // ---- Steam download ----
    DownloadChip {
        visible: root.isC0 && Steam.active && !Desk.gameMode
        anchors.verticalCenter: parent.verticalCenter
    }

    // ---- shelf ----
    MouseArea {
        visible: root.isC0 && Shelf.items.length > 0
        width: shelfRow.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = "shelf" }
        Row { id: shelfRow; spacing: Theme.px(5); anchors.verticalCenter: parent.verticalCenter
            Glyph { text: "\uf187"; size: Theme.px(11); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
            Text { text: Shelf.items.length; color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(12) } } }
    }

    // ---- context-aware Git branch chip ----
    Row {
        visible: root.isC0 && Config.s.showGitChip && GitContext.branch !== "" && !Desk.gameMode
        spacing: Theme.px(5)
        anchors.verticalCenter: parent.verticalCenter
        Glyph { text: "\uf126"; size: Theme.px(11); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
        Text {
            text: GitContext.branch.length > 16 ? GitContext.branch.slice(0, 15) + "…" : GitContext.branch
            color: Theme.pillDim
            anchors.verticalCenter: parent.verticalCenter
            font { family: Theme.fontMono; pixelSize: Theme.px(11) }
        }
        Rectangle {
            visible: GitContext.dirty
            width: Theme.px(5); height: width; radius: width / 2
            color: Theme.warn
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // ---- compact game-mode GPU temp badge ----
    Row {
        visible: root.isC0 && Desk.gameMode
        spacing: Theme.px(5)
        anchors.verticalCenter: parent.verticalCenter
        Glyph { text: "\uf11b"; size: Theme.px(11); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
        Text {
            text: Math.round(Stats.gpuTemp) + "°"
            color: Stats.gpuTemp >= 85 ? Theme.error : Theme.pillDim
            anchors.verticalCenter: parent.verticalCenter
            font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold }
        }
    }

    // ---- clock, with a ring that fills as the song plays. click = calendar ----
    MouseArea {
        visible: root.isC0
        width: clockRow.implicitWidth; height: Theme.px(26)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = "calendar" }
        Row {
            id: clockRow
            spacing: Theme.px(7)
            anchors.verticalCenter: parent.verticalCenter
            Item {
                id: ring
                visible: Config.s.showClockRing
                width: Theme.px(Config.s.wavy ? 19 : 16); height: width
                anchors.verticalCenter: parent.verticalCenter
                readonly property real frac: Media.active && Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0
                WavyProgress {
                    anchors.fill: parent
                    visible: Config.s.wavy
                    progress: ring.frac
                    stroke: Theme.px(2); amp: Theme.px(1.1); waves: 8
                    music: true
                    track: Qt.rgba(1, 1, 1, 0.14)
                }
                Shape {
                    visible: !Config.s.wavy
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Qt.rgba(1, 1, 1, 0.14); strokeWidth: Theme.px(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1.5); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeColor: Theme.primary; strokeWidth: Theme.px(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1.5); radiusY: radiusX; startAngle: -90; sweepAngle: 360 * ring.frac }
                    }
                }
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

    // ---- Control Center button ----
    MouseArea {
        id: ccBtn
        visible: Config.s.showCcButton
        width: Theme.px(26); height: Theme.px(26)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = "control" }
        Rectangle { anchors.fill: parent; radius: height / 2
            color: Qt.rgba(1, 1, 1, ccBtn.containsMouse ? 0.12 : 0.05)
            scale: ccBtn.pressed ? 0.9 : 1
            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } } }
        Glyph { anchors.centerIn: parent; text: "\uf1de"; size: Theme.px(11); color: ccBtn.containsMouse ? Theme.primary : Theme.pillText }
    }

    // ---- page 1: today (click = calendar) ----
    MouseArea {
        visible: root.page === 1
        width: todayRow.implicitWidth; height: Theme.px(26)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = "calendar" }
        Row {
            id: todayRow
            spacing: Theme.px(12)
            anchors.verticalCenter: parent.verticalCenter
            SystemClock { id: clk1; precision: SystemClock.Minutes }
            readonly property var d: clk1.date
            readonly property int doy: Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 86400000)
            readonly property int week: { const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate())); const day = t.getUTCDay() || 7; t.setUTCDate(t.getUTCDate() + 4 - day); return Math.ceil(((t - Date.UTC(t.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7) }
            Glyph { text: "\uf133"; size: Theme.px(12); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatDate(parent.d, "dddd, MMMM d"); color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold } }
            Text { anchors.verticalCenter: parent.verticalCenter
                text: "week " + parent.week + "  ·  day " + parent.doy + "  ·  " + (new Date(parent.d.getFullYear(), 11, 31) - parent.d > 0 ? Math.ceil((new Date(parent.d.getFullYear(), 11, 31) - parent.d) / 86400000) : 0) + " left"
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
        }
    }

    // ---- page 2: system at a glance ----
    Row {
        visible: root.page === 2
        spacing: Theme.px(14)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: [["CPU", Stats.cpu], ["GPU", Stats.gpu], ["VRAM", Stats.vram], ["RAM", Stats.ram]]
            delegate: Row {
                required property var modelData
                spacing: Theme.px(6)
                anchors.verticalCenter: parent.verticalCenter
                Text { text: parent.modelData[0]; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } }
                Rectangle {
                    width: Theme.px(46); height: Theme.px(6); radius: 3; color: Qt.rgba(1, 1, 1, 0.12)
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle { height: parent.height; radius: 3; width: parent.width * Math.min(1, parent.parent.modelData[1])
                        color: parent.parent.modelData[1] > 0.9 ? Theme.error : parent.parent.modelData[1] > 0.75 ? Theme.warn : Theme.primary
                        Behavior on width { NumberAnimation { duration: 400 } } }
                }
            }
        }
    }
}
