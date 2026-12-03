import QtQuick
import qs.core
import qs.services

// Reactive 8x8 pixel-art cat companion for the Center Island pill.
// Bops to music & bass kicks, alerts on unread notifications, naps in DND/Focus, and loves pets.
MouseArea {
    id: root
    property color catColor: Theme.primary
    property color eyeColor: Theme.pitchBase
    property real pxSize: Math.max(2, Math.round(Theme.px(2.4)))

    implicitWidth: 8 * pxSize
    implicitHeight: 8 * pxSize
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    readonly property var fSit: [
        " ##  ## ",
        "########",
        "#E####E#",
        "########",
        "########",
        " ###### ",
        "  ####  ",
        "  ####  "
    ]
    readonly property var fBlink: [
        " ##  ## ",
        "########",
        "########",
        "########",
        "########",
        " ###### ",
        "  ####  ",
        "  ####  "
    ]
    readonly property var fWalkA: [
        " #     #",
        "########",
        "#E######",
        "########",
        "########",
        " ###### ",
        " # ## # ",
        "  #  #  "
    ]
    readonly property var fWalkB: [
        " #     #",
        "########",
        "#E######",
        "########",
        "########",
        " ###### ",
        "  ## #  ",
        "  #   # "
    ]
    readonly property var fSleep: [
        "        ",
        " #      ",
        "########",
        "########",
        "########",
        "########",
        " ###### ",
        "       #"
    ]
    readonly property var fAlert: [
        " ##  ## ",
        "########",
        "#EE##EE#",
        "########",
        "########",
        " ###### ",
        "  ####  ",
        "  ####  "
    ]

    readonly property var sequences: ({
        idle:  [fSit, fSit, fSit, fBlink],
        walk:  [fWalkA, fWalkB],
        sleep: [fSleep],
        bop:   [fSit, fSit],
        alert: [fAlert, fSit, fAlert, fSit]
    })

    property string internalState: "idle"
    property bool happy: false
    readonly property bool sleepy: Desk.dnd || Focus.active
    readonly property string catState: happy ? "bop"
                                     : Notifs.unread > 0 ? "alert"
                                     : sleepy ? "sleep"
                                     : Media.playing ? "bop"
                                     : internalState
    property int frameIdx: 0
    property int walkDir: 1
    property real bopY: 0

    onClicked: {
        happy = true
        heartPop.restart()
        happyTimer.restart()
    }
    Timer { id: happyTimer; interval: 1800; onTriggered: root.happy = false }

    SequentialAnimation on bopY {
        running: root.visible && !Desk.gameMode && root.catState === "bop"
        loops: Animation.Infinite
        NumberAnimation { to: -Theme.px(2.5); duration: 240; easing.type: Easing.OutSine }
        NumberAnimation { to: 0; duration: 240; easing.type: Easing.InSine }
    }

    Connections {
        target: Wave
        function onKick(strength) {
            if (root.visible && !Desk.gameMode && Media.playing && !root.sleepy) kickHop.restart()
        }
    }
    SequentialAnimation {
        id: kickHop
        NumberAnimation { target: root; property: "bopY"; to: -Theme.px(4); duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "bopY"; to: 0; duration: 150; easing.type: Easing.InQuad }
    }

    onCatStateChanged: { bopY = 0; frameIdx = 0; canvas.requestPaint() }
    onCatColorChanged: canvas.requestPaint()
    onEyeColorChanged: canvas.requestPaint()
    onPxSizeChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        transform: [
            Scale { xScale: root.catState === "walk" ? root.walkDir : 1; origin.x: canvas.width / 2 },
            Translate { y: root.bopY }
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
            for (let row = 0; row < sprite.length; row++) {
                const line = sprite[row]
                for (let col = 0; col < line.length; col++) {
                    const ch = line[col]
                    if (ch === " ") continue
                    ctx.fillStyle = ch === "E" ? eye : bdy
                    ctx.fillRect(col * p, row * p, p, p)
                }
            }
        }
    }

    // Tiny pixel Santa hat perched on top of the cat during holiday mode
    Canvas {
        id: santaHat
        visible: Desk.festive && Config.s.petSantaHat
        width: root.width
        height: 4 * root.pxSize
        y: -3 * root.pxSize
        transform: [
            Scale { xScale: root.catState === "walk" ? root.walkDir : 1; origin.x: santaHat.width / 2 },
            Translate { y: root.bopY + (root.catState === "sleep" ? 2 * root.pxSize : 0) }
        ]
        readonly property var hatGrid: [
            "    WW  ",
            "   RRW  ",
            "  RRRR  ",
            " WWWWWW "
        ]
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const p = root.pxSize
            for (let r = 0; r < hatGrid.length; r++) {
                for (let c = 0; c < hatGrid[r].length; c++) {
                    const ch = hatGrid[r][c]
                    if (ch === " ") continue
                    ctx.fillStyle = ch === "R" ? "#d7263d" : "#f4f1ec"
                    ctx.fillRect(c * p, r * p, p, p)
                }
            }
        }
    }

    // Floating heart on click
    Text {
        id: heart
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

    // Alert "!" or Sleep "z" indicator
    Text {
        visible: root.catState === "alert" || root.catState === "sleep"
        text: root.catState === "alert" ? "!" : "z"
        color: root.catState === "alert" ? Theme.error : Theme.pillDim
        anchors { right: parent.right; top: parent.top; topMargin: -Theme.px(5); rightMargin: -Theme.px(4) }
        font { family: Theme.fontMono; pixelSize: Theme.px(8); weight: Font.Black }
    }

    Timer {
        interval: root.catState === "bop" ? 260
                : root.catState === "walk" ? 210
                : root.catState === "alert" ? 240
                : root.catState === "sleep" ? 6000 : 520
        running: root.visible && !Desk.gameMode
        repeat: true
        onTriggered: {
            const seq = root.sequences[root.catState]
            root.frameIdx = (root.frameIdx + 1) % (seq ? seq.length : 1)
            canvas.requestPaint()
        }
    }

    Timer {
        interval: 6500
        running: root.visible && !Desk.gameMode && !Media.playing && !root.sleepy && Notifs.unread === 0
        repeat: true
        onTriggered: {
            const r = Math.random()
            if (r < 0.45) root.internalState = "idle"
            else if (r < 0.80) { root.internalState = "walk"; root.walkDir = Math.random() < 0.5 ? 1 : -1 }
            else root.internalState = "sleep"
        }
    }
}
