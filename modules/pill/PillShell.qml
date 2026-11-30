import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// The pill (look after ChillPill-Shell, GPL-3.0, by LUCKYS1NGHH): one near-black
// pill that IS the bar, and morphs in place into Spotlight or the Control Center.
// Sits at the bottom edge here because Noctalia still owns the top of the work monitors.
//   left click on the pill: control center · Desk.launcherOpen: spotlight · Esc / click outside: back
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    // which layer this pill shows (services/Island.qml ranks them)
    readonly property string mode: Island.layer(modelData.name)
    readonly property bool open: mode === "spotlight" || mode === "control" || mode === "settings" || mode === "notes" || mode === "shelf" || mode === "ask"
    readonly property bool rest: mode === "rest"

    readonly property int barH: Theme.px(38)
    readonly property int sideGap: Theme.px(10)
    // with the screen frame on, the islands sit right on its bottom band
    readonly property bool framed: Config.s.frame === "all" || (Config.s.frame === "work" && modelData.name !== "HDMI-A-1")
    readonly property int edgeGap: framed ? Theme.px(Config.s.frameWidth) : Theme.px(10)
    readonly property int maxH: Theme.px(560)

    anchors { bottom: true; left: true; right: true }
    // tall enough to reach the middle of the screen when Spotlight rises or the volume dial is on
    readonly property bool tall: Config.s.spotRise || Config.s.osdStyle === "dial"
    implicitHeight: tall ? Math.max(maxH + edgeGap, Math.round(modelData.height / 2 + Theme.px(340))) : maxH + edgeGap
    readonly property real winY: modelData.height - height        // this window's top on the screen
    exclusiveZone: barH + edgeGap * 2
    color: "transparent"
    WlrLayershell.namespace: "glory-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // clicks outside the pill go through; while open, the whole strip catches them to close
    mask: Region { item: win.open ? catcher : pill; Region { item: bubble } Region { item: leftPill } Region { item: rightPill } }

    function close() { Desk.pillState = ""; Desk.launcherOpen = false }

    MouseArea { id: catcher; anchors.fill: parent; enabled: win.open; onClicked: win.close() }

    // ---- the pill ----------------------------------------------------------
    readonly property real wantW: mode === "spotlight" ? Theme.px(520)
                                : mode === "settings" ? settings.implicitWidth
                                : mode === "notes" ? notes.implicitWidth
                                : mode === "ask" ? ask.implicitWidth
                                : mode === "shelf" ? shelf.implicitWidth
                                : mode === "song" ? song.implicitWidth
                                : mode === "control" ? cc.implicitWidth
                                : mode === "peek" ? peekView.implicitWidth
                                : mode === "approve" ? approve.implicitWidth
                                : mode === "glance" ? glance.implicitWidth
                                : mode === "splash" ? splash.implicitWidth
                                : mode === "done" ? done.implicitWidth
                                : mode === "osd" ? osd.implicitWidth
                                : bar.implicitWidth + Theme.px(18)
    readonly property real wantH: mode === "spotlight" ? spot.implicitHeight
                                : mode === "settings" ? settings.implicitHeight
                                : mode === "notes" ? notes.implicitHeight
                                : mode === "ask" ? ask.implicitHeight
                                : mode === "shelf" ? shelf.implicitHeight
                                : mode === "song" ? song.implicitHeight
                                : mode === "control" ? cc.implicitHeight
                                : mode === "approve" ? approve.implicitHeight
                                : mode === "glance" ? glance.implicitHeight
                                : mode === "splash" ? splash.implicitHeight
                                : mode === "done" ? done.implicitHeight
                                : barH

    // liquid squash-and-stretch on every morph (idea: eqsh UILiquid, Apache-2.0)
    onModeChanged: {
        if (Config.s.liquid && Motion.scale > 0) squish.restart()
        if (Config.s.goo && Motion.scale > 0) gooAnim.restart()
    }
    SequentialAnimation {
        id: squish
        ParallelAnimation {
            NumberAnimation { target: squash; property: "xScale"; to: 1.045; duration: Motion.ms(90); easing.type: Easing.OutQuad }
            NumberAnimation { target: squash; property: "yScale"; to: 0.94; duration: Motion.ms(90); easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: squash; property: "xScale"; to: 1; duration: Motion.ms(520); easing.type: Easing.OutElastic; easing.amplitude: 1.0; easing.period: 0.42 }
            NumberAnimation { target: squash; property: "yScale"; to: 1; duration: Motion.ms(520); easing.type: Easing.OutElastic; easing.amplitude: 1.0; easing.period: 0.42 }
        }
    }

    Rectangle {
        id: pill
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: win.edgeGap + rise }
        width: win.wantW
        height: win.wantH
        // Spotlight lifts off the edge and springs to the middle of the screen (idea: liquid-glass)
        property real rise: win.mode === "spotlight" && Config.s.spotRise && win.tall ? Math.max(0, win.modelData.height / 2 - height / 2 - win.edgeGap) : 0
        Behavior on rise { SpringAnimation { spring: 3.2; damping: 0.34; epsilon: 0.5 } }
        // liquid glass: the rim bends what's behind (wallpaper at rest, the live screen when open)
        Refraction {
            target: pill; screen: win.modelData
            source: win.open ? "screen" : "wallpaper"
            radius: pill.radius; windowY: win.winY; follow: pill.rise
            strength: Theme.skin === "liquid" ? 1 : 0
        }
        ChromeEdge { radius: pill.radius; screen: win.modelData; windowY: win.winY; restIntensity: win.open ? 0.6 : 0.42 }
        radius: win.open || win.mode === "approve" || win.mode === "glance" || (win.mode === "song" && Recognize.state === "found") ? Theme.panelRadius : Theme.pillRound(height)
        color: Theme.pitch
        border.width: Theme.pillEdgeW
        border.color: Theme.pillEdge
        clip: true
        // hover: lean toward the cursor and swell a little; press: squish
        readonly property bool hovered: hov.hovered && win.rest
        readonly property real leanX: hovered && Config.s.lean ? (hov.point.position.x - width / 2) / Math.max(1, width / 2) * Theme.px(5) : 0
        property real touch: !win.rest || !Config.s.lean ? 1 : clicker.pressed ? 0.965 : hovered ? 1.018 : 1
        Behavior on touch { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.001 } }
        transform: [
            Scale { id: squash; origin.x: pill.width / 2; origin.y: pill.height },
            Scale { origin.x: pill.width / 2; origin.y: pill.height; xScale: pill.touch + pill.beat * 0.014; yScale: pill.touch + pill.beat * 0.03 },
            Translate { x: pill.leanX + pill.swipeX; Behavior on x { SpringAnimation { spring: 4; damping: 0.35; epsilon: 0.05 } } }
        ]
        HoverHandler { id: hov
            onHoveredChanged: {
                if (!hovered && win.mode === "glance") glanceOff.restart(); else glanceOff.stop()
                // hover peek: stats marquee after a short hover on the resting pill
                if (hovered && win.rest && Config.s.hoverPeek) { peekOff.stop(); peekOn.restart() }
                else if (!hovered) { peekOn.stop(); peekOff.restart() }
            } }
        Timer { id: peekOn; interval: 450; onTriggered: if (hov.hovered && win.rest) Island.statsPeek(win.modelData.name, true) }
        Timer { id: peekOff; interval: 260; onTriggered: Island.statsPeek(win.modelData.name, false) }
        Timer { id: glanceOff; interval: 280; onTriggered: Island.glance(win.modelData.name, false) }
        // beat: a quick bump and an outline flash on bass hits while music plays
        property real beat: 0
        property real swipeX: 0
        // neon: a soft glow halo just outside the edge
        Rectangle {
            visible: Theme.skin === "neon"
            anchors.fill: parent; anchors.margins: -Theme.px(3)
            radius: parent.radius + Theme.px(3)
            color: "transparent"; border.width: Theme.px(3)
            border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
            z: -1
        }
        // skin change: a light sweep across the pill (idea: iNiR FamilyTransitionOverlay)
        Rectangle {
            id: shine
            z: 20
            width: pill.width * 0.45; height: pill.height
            x: -width
            visible: shineAnim.running
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.28) }
                GradientStop { position: 1; color: "transparent" }
            }
            NumberAnimation on x { id: shineAnim; running: false; from: -shine.width; to: pill.width; duration: 650; easing.type: Easing.InOutCubic }
        }
        Connections {
            target: Theme
            function onSkinChanged() { shineAnim.restart(); squish.restart() }
        }
        Connections {
            target: Wave
            function onKick(k) { if (Config.s.beatGlow && win.rest && Motion.scale > 0) { beatAnim.stop(); pill.beat = k; beatAnim.start() } }
        }
        NumberAnimation { id: beatAnim; target: pill; property: "beat"; to: 0; duration: 380; easing.type: Easing.OutCubic }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: Theme.px(2)
            border.color: Theme.primary
            opacity: pill.beat * 0.9
            z: 10
        }
        Behavior on width { SpringAnimation { spring: Motion.islandSpring.spring; damping: Motion.islandSpring.damping; epsilon: 0.5 } }
        Behavior on height { SpringAnimation { spring: Motion.islandSpring.spring; damping: Motion.islandSpring.damping; epsilon: 0.5 } }
        Behavior on radius { NumberAnimation { duration: 160 } }

        // left click anywhere on the collapsed pill (not on a module) opens the control center
        MouseArea {
            id: clicker
            anchors.fill: parent
            enabled: win.rest || win.mode === "peek"
            acceptedButtons: Qt.LeftButton
            // swipe (idea: Tide): drag sideways with a rubber band. On the "now" page with music
            // it skips tracks, otherwise it flips pages. A plain click still opens the control center.
            property real startX: 0
            property bool swiped: false
            onPressed: e => { startX = e.x; swiped = false }
            onPositionChanged: e => {
                if (!pressed) return
                const dx = e.x - startX
                if (Math.abs(dx) > Theme.px(6)) swiped = true
                pill.swipeX = Math.sign(dx) * (1 - Math.exp(-Math.abs(dx) / Theme.px(90))) * Theme.px(46)
            }
            onReleased: e => {
                const dx = e.x - startX
                pill.swipeX = 0
                if (Math.abs(dx) < Theme.px(70)) return
                if (bar.page === 0 && Media.active) { if (dx < 0) Media.next(); else Media.previous() }
                else { bar.page = (bar.page + (dx < 0 ? 1 : 2)) % 3; pageHome.restart() }
                squish.restart()
            }
            onClicked: { if (swiped) return; Desk.pillScreen = win.modelData.name; Desk.pillState = "control" }
        }

        // scroll the centre pill to flip pages (now · today · system); snaps back after 8 s
        WheelHandler {
            enabled: win.rest
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => {
                const d = Math.abs(e.angleDelta.x) > Math.abs(e.angleDelta.y) ? e.angleDelta.x : e.angleDelta.y
                if (pageStep.running || Math.abs(d) < 30) return
                bar.page = (bar.page + (d < 0 ? 1 : 2)) % 3
                pageStep.start(); pageHome.restart(); squish.restart()
            }
        }
        Timer { id: pageStep; interval: 260 }
        Timer { id: pageHome; interval: 8000; onTriggered: bar.page = 0 }
        Row {      // page dots
            visible: bar.page !== 0 && win.rest
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(3) }
            spacing: Theme.px(4)
            Repeater { model: 3; delegate: Rectangle { required property int index; width: Theme.px(4); height: width; radius: width / 2
                color: index === bar.page ? Theme.primary : Qt.rgba(1, 1, 1, 0.25) } }
        }

        // drop files on the pill to shelve them
        DropArea {
            id: drop
            anchors.fill: parent
            enabled: Config.s.shelf
            keys: ["text/uri-list"]
            onEntered: d => { d.accept(Qt.CopyAction) }
            onDropped: d => {
                const urls = d.hasUrls ? d.urls.map(String) : (d.getDataAsString("text/uri-list") ?? "").split(/\r?\n/).filter(x => x && !x.startsWith("#"))
                Shelf.add(urls)
                d.accept(Qt.CopyAction)
            }
        }
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            visible: drop.containsDrag
            color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18)
            border.width: Theme.px(2); border.color: Theme.primary
            z: 20
            Text { anchors.centerIn: parent; text: "drop to shelve"; color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold } }
        }
        Connections {
            target: Shelf
            function onGulped() { gulp.restart() }
        }
        SequentialAnimation {
            id: gulp
            NumberAnimation { target: squash; property: "xScale"; to: 0.9; duration: 110; easing.type: Easing.InQuad }
            NumberAnimation { target: squash; property: "xScale"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 3 }
        }

        PillGauge {
            anchors.fill: parent
            opacity: win.rest && Config.s.gauge ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }

        PillBar {
            id: bar
            anchors.centerIn: parent
            part: "center"
            screenName: win.modelData.name
            opacity: win.rest ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            onStatsHover: (on, item) => { statsCard.anchorItem = item; statsCard.visible = on && win.rest }
        }

        Spotlight {
            id: spot
            width: Theme.px(520)
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "spotlight"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }

        PillOsd {
            id: osd
            anchors.centerIn: parent
            width: implicitWidth; height: win.barH
            opacity: win.mode === "osd" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        PillSplash {
            id: splash
            anchors.centerIn: parent
            width: implicitWidth; height: implicitHeight
            opacity: win.mode === "splash" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
        PillGlance {
            id: glance
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: implicitWidth; height: implicitHeight
            opacity: win.mode === "glance" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
        PillDone {
            id: done
            anchors.centerIn: parent
            width: implicitWidth; height: implicitHeight
            opacity: win.mode === "done" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
        PillApprove {
            id: approve
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: implicitWidth
            opacity: win.mode === "approve" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }

        PillSong {
            id: song
            anchors.centerIn: parent
            width: implicitWidth; height: implicitHeight
            opacity: win.mode === "song" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
        PillNotes {
            id: notes
            width: implicitWidth; height: implicitHeight
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "notes"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }
        PillAsk {
            id: ask
            width: implicitWidth; height: implicitHeight
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "ask"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }
        PillShelf {
            id: shelf
            width: implicitWidth; height: implicitHeight
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "shelf"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }

        Settings {
            id: settings
            width: implicitWidth; height: implicitHeight
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "settings"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }

        PillPeek {
            id: peekView
            anchors.centerIn: parent
            width: implicitWidth; height: win.barH
            running: win.mode === "peek"
            opacity: running ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
        ControlCenter {
            id: cc
            width: implicitWidth
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "control"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }
    }

    // ---- goo: liquid necks between the islands while the centre morphs ----
    property real gooK: 0
    SequentialAnimation {
        id: gooAnim
        NumberAnimation { target: win; property: "gooK"; to: Theme.px(34); duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: win; property: "gooK"; to: 0; duration: Motion.ms(900); easing.type: Easing.OutCubic }
    }
    ShaderEffect {
        id: goo
        visible: Config.s.goo && win.gooK > 0.5
        z: -1
        x: 0; width: parent.width
        y: pill.y + pill.height - win.barH - Theme.px(24); height: win.barH + Theme.px(30)
        function r(it) { return Qt.vector4d(it.x - x, it.y - y, it.width, it.height) }
        property vector4d a: r(leftPill)
        property vector4d b: Qt.vector4d(pill.x - x, pill.y + pill.height - win.barH - y, pill.width, win.barH)
        property vector4d c: r(rightPill)
        property vector4d radii: Qt.vector4d(win.barH / 2, win.barH / 2, win.barH / 2, win.gooK)
        property vector4d size: Qt.vector4d(width, height, leftPill.visible ? 1 : 0, rightPill.visible ? 1 : 0)
        property vector4d col: Qt.vector4d(Theme.pitch.r, Theme.pitch.g, Theme.pitch.b, Theme.pitch.a)
        fragmentShader: Qt.resolvedUrl("../../shaders/goo.v1.frag.qsb")
    }

    // ---- volume dial in the middle of the screen (Settings → Pill → OSD = Dial) ----
    VolumeDial {
        screen: win.modelData
        windowY: win.winY
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.height - win.modelData.height / 2 - height / 2
        reveal: Config.s.osdStyle === "dial" && win.tall && Island.osdOn && Island.live === win.modelData.name ? 1 : 0
        Behavior on reveal { SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.01 } }
    }

    // ---- side islands: workspaces on the left, system on the right ----
    // They ride the centre pill's edges, so when it opens they get pushed aside.
    component Side: Rectangle {
        id: side
        property string part: ""
        property alias row: sideBar
        height: win.barH
        width: sideBar.implicitWidth + Theme.px(18)
        visible: sideBar.implicitWidth > 2
        radius: Theme.pillRound(height)
        color: Theme.pitch
        border.width: Theme.pillEdgeW; border.color: Theme.pillEdge
        anchors.bottom: parent.bottom; anchors.bottomMargin: win.edgeGap
        opacity: win.open ? 0.0 : 1
        scale: win.open ? 0.92 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.ms(180) } }
        Behavior on scale { SpringAnimation { spring: 4; damping: 0.32 } }
        Behavior on width { NumberAnimation { duration: Motion.ms(180); easing.type: Easing.OutCubic } }
        Refraction { target: side; screen: win.modelData; radius: side.radius; windowY: win.winY; strength: Theme.skin === "liquid" ? side.opacity : 0 }
        ChromeEdge { radius: side.radius; screen: win.modelData; windowY: win.winY; restIntensity: 0.36; opacity: side.opacity }
        MouseArea {
            anchors.fill: parent
            enabled: win.rest
            onClicked: { Desk.pillScreen = win.modelData.name; Desk.pillState = "control" }
        }
        PillBar {
            id: sideBar
            anchors.centerIn: parent
            part: side.part
            screenName: win.modelData.name
            onStatsHover: (on, item) => { statsCard.anchorItem = item; statsCard.visible = on && win.rest }
            onWsHover: (ws, item) => win.peekWs(ws, item)
        }
    }
    Side { id: leftPill; part: "left"; anchors.right: pill.left; anchors.rightMargin: win.sideGap }
    Side { id: rightPill; part: "right"; anchors.left: pill.right; anchors.leftMargin: win.sideGap }

    // ---- workspace peek: hover a workspace for live previews of its windows ----
    function peekWs(ws, item) {
        if (ws && Config.s.wsPreviews && win.rest && ws.toplevels.values.length > 0) {
            peekHide.stop(); peek.ws = ws; peek.anchorItem = item; peekShow.restart()
        } else { peekShow.stop(); peekHide.restart() }
    }
    Timer { id: peekShow; interval: 320; onTriggered: peek.visible = true }
    Timer { id: peekHide; interval: 260; onTriggered: if (!peekHov.hovered) peek.visible = false }
    PopupWindow {
        id: peek
        property var ws: null
        property Item anchorItem: null
        visible: false
        anchor.item: anchorItem ?? leftPill
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -Theme.px(14)
        anchor.adjustment: PopupAdjustment.Slide
        readonly property var wins: ws ? ws.toplevels.values : []
        implicitWidth: Math.max(Theme.px(200), peekRow.implicitWidth + Theme.px(24))
        implicitHeight: peekRow.implicitHeight + Theme.px(24)
        color: "transparent"
        Rectangle {
            anchors.fill: parent
            radius: Theme.skin === "block" ? Theme.px(10) : Theme.px(16)
            color: Theme.pitch
            border.width: Theme.pillEdgeW; border.color: Theme.pillEdge
            HoverHandler { id: peekHov; onHoveredChanged: if (!hovered) peekHide.restart(); else peekHide.stop() }
            Row {
                id: peekRow
                anchors.centerIn: parent
                spacing: Theme.px(10)
                Repeater {
                    model: peek.visible ? peek.wins.slice(0, 5) : []
                    delegate: MouseArea {
                        id: th
                        required property var modelData
                        width: Theme.px(220); height: shot.height + Theme.px(26)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { th.modelData.wayland?.activate(); peek.visible = false }
                        scale: containsMouse ? 1.03 : 1
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Rectangle {
                            id: frame
                            width: parent.width; height: shot.height
                            radius: Theme.px(10); color: Theme.pitchCard
                            border.width: th.containsMouse ? 2 : 0; border.color: Theme.primary
                            clip: true
                            ScreencopyView {
                                id: shot
                                width: parent.width
                                height: hasContent && sourceSize.width > 0 ? Math.min(Theme.px(160), width * sourceSize.height / sourceSize.width) : Theme.px(124)
                                captureSource: peek.visible ? th.modelData.wayland : null
                                live: true
                                constraintSize: Qt.size(width * 2, Theme.px(320))
                            }
                        }
                        Text {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: Theme.px(22); verticalAlignment: Text.AlignVCenter
                            text: th.modelData.title; elide: Text.ElideRight; color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                        }
                    }
                }
            }
        }
    }
    IpcHandler {
        target: "peek-" + win.modelData.name
        function show(id: string): void { const w = Hyprland.workspaces.values.find(x => String(x.id) === id.replace(/\D/g, "")); if (w) { peek.ws = w; peek.anchorItem = null; peek.visible = true } }
        function hide(): void { peek.visible = false }
    }

    // ---- shockwave: a ring leaves the centre pill on hard bass hits ----
    Repeater {
        id: waves
        model: 4
        delegate: Rectangle {
            id: wave
            required property int index
            anchors.centerIn: pill
            width: pill.width; height: pill.height
            radius: pill.radius
            color: "transparent"
            border.width: Theme.px(2)
            border.color: Theme.primary
            opacity: 0
            visible: opacity > 0.01
            function fire(k) { boom.stop(); scale = 1; opacity = 0.75 * k; boom.start() }
            ParallelAnimation {
                id: boom
                NumberAnimation { target: wave; property: "scale"; to: 1.35; duration: 700; easing.type: Easing.OutCubic }
                NumberAnimation { target: wave; property: "opacity"; to: 0; duration: 700; easing.type: Easing.OutQuad }
            }
        }
    }
    property int waveNext: 0
    Connections {
        target: Wave
        function onKick(k) {
            if (!Config.s.shockwave || !win.rest || Motion.scale <= 0 || k < 0.6) return
            waves.itemAt(win.waveNext % 4)?.fire(k)
            win.waveNext++
        }
    }

    // ---- December: snow drifting onto the pill and a Santa hat on its end ----
    readonly property bool festive: Config.s.season === "on" || (Config.s.season === "auto" && new Date().getMonth() === 11)
    Item {
        id: snow
        visible: win.festive && win.rest && Motion.scale > 0
        anchors { bottom: pill.top; bottomMargin: -Theme.px(4) }
        x: (leftPill.visible ? leftPill.x : pill.x) - Theme.px(40)
        width: (rightPill.visible ? rightPill.x + rightPill.width : pill.x + pill.width) - x + Theme.px(40); height: Theme.px(150)
        Repeater {
            model: 40
            delegate: Rectangle {
                id: flake
                required property int index
                readonly property real seed: (index * 9301 + 49297) % 233280 / 233280
                width: Theme.px(2.5 + seed * 3.5); height: width; radius: width / 2
                color: "white"
                opacity: 0.35 + seed * 0.5
                x: (snow.width * ((index * 0.6180339) % 1)) + Math.sin(y / Theme.px(14) + index) * Theme.px(5)
                NumberAnimation on y {
                    running: snow.visible
                    loops: Animation.Infinite
                    from: -Theme.px(10) - flake.seed * snow.height; to: snow.height
                    duration: 4200 + flake.seed * 4800
                }
            }
        }
    }
    Item {
        id: hat
        visible: win.festive && win.rest
        width: Theme.px(30); height: Theme.px(26)
        readonly property Item host: leftPill.visible ? leftPill : pill
        x: host.x + Theme.px(2); y: host.y - height + Theme.px(9)
        rotation: -22
        transformOrigin: Item.BottomRight
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {          // red cone, flopping to the left
                fillColor: "#d7263d"; strokeColor: "transparent"
                startX: hat.width * 0.12; startY: hat.height * 0.82
                PathQuad { x: hat.width * 0.16; y: hat.height * 0.16; controlX: hat.width * 0.02; controlY: hat.height * 0.36 }
                PathQuad { x: hat.width * 0.95; y: hat.height * 0.82; controlX: hat.width * 0.7; controlY: hat.height * 0.1 }
                PathLine { x: hat.width * 0.12; y: hat.height * 0.82 }
            }
        }
        Rectangle { x: 0; y: hat.height * 0.72; width: hat.width; height: hat.height * 0.26; radius: height / 2; color: "#f4f1ec" }
        Rectangle { x: hat.width * 0.06; y: hat.height * 0.04; width: Theme.px(8); height: width; radius: width / 2; color: "#f4f1ec" }
    }

    // second live activity splits off into its own bubble beside the pill
    Rectangle {
        id: bubble
        readonly property var extra: Timers.items.length > 1 ? Timers.items[1] : null
        anchors { left: rightPill.visible ? rightPill.right : pill.right; leftMargin: Theme.px(8); verticalCenter: pill.verticalCenter }
        width: extra ? bubbleRow.implicitWidth + Theme.px(12) : 0
        height: win.barH
        radius: Theme.pillRound(height)
        color: Theme.pitch
        border.width: Theme.pillEdgeW; border.color: Theme.pillEdge
        visible: extra !== null && win.rest
        scale: visible ? 1 : 0.4
        Behavior on scale { SpringAnimation { spring: 4.5; damping: 0.3 } }
        Row {
            id: bubbleRow
            anchors.centerIn: parent
            spacing: Theme.px(6)
            ActivityChip { visible: bubble.extra !== null; item: bubble.extra ?? ({ kind: "timer", paused: true, left: 0, total: 1 }) }
            Text {
                visible: Timers.items.length > 2
                anchors.verticalCenter: parent.verticalCenter
                text: "+" + (Timers.items.length - 2); color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(10) }
            }
        }
    }

    // hover card for the stats module: full numbers, temps, RAM, weather
    IpcHandler {
        target: "pill-" + win.modelData.name
        function stats(on: bool): void { statsCard.anchorItem = null; statsCard.visible = on }
        function page(n: string): void { bar.page = parseInt(n.replace(/\D/g, "")) % 3; pageHome.restart() }
    }
    PopupWindow {
        id: statsCard
        property Item anchorItem: null
        visible: false
        anchor.item: anchorItem ?? pill
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -Theme.px(12)
        anchor.adjustment: PopupAdjustment.Slide
        implicitWidth: Theme.px(280)
        implicitHeight: statsCol.implicitHeight + Theme.px(28)
        color: "transparent"

        component Line: Item {
            property string k: ""
            property string v: ""
            property real frac: -1
            property color tint: Theme.pillText
            width: statsCol.width; height: frac >= 0 ? Theme.px(30) : Theme.px(18)
            Text { text: parent.k; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            Text { anchors.right: parent.right; text: parent.v; color: parent.tint; font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium } }
            Rectangle {
                visible: parent.frac >= 0
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Theme.px(6) }
                height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.10)
                Rectangle { height: parent.height; radius: 2; width: parent.width * Math.max(0, Math.min(1, parent.parent.frac)); color: parent.parent.tint
                    Behavior on width { NumberAnimation { duration: 300 } } }
            }
        }
        function heat(t) { return t >= 85 ? Theme.error : t >= 72 ? Theme.warn : Theme.pillText }

        Rectangle {
            anchors.fill: parent
            radius: Theme.skin === "block" ? Theme.px(10) : Theme.px(16)
            color: Theme.pitch
            border.width: Theme.pillEdgeW; border.color: Theme.pillEdge
            Column {
                id: statsCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(14) }
                spacing: Theme.px(4)
                Line { k: "CPU  " + Math.round(Stats.cpuTemp) + "°C"; v: Math.round(Stats.cpu * 100) + "%"; frac: Stats.cpu; tint: statsCard.heat(Stats.cpuTemp) }
                Sparkline { width: parent.width; height: Theme.px(22); values: Stats.cpuHist; max: 1; color: statsCard.heat(Stats.cpuTemp) === Theme.pillText ? Theme.primary : statsCard.heat(Stats.cpuTemp) }
                Line { k: "GPU  " + Math.round(Stats.gpuTemp) + "°C"; v: Math.round(Stats.gpu * 100) + "%"; frac: Stats.gpu; tint: statsCard.heat(Stats.gpuTemp) }
                Sparkline { width: parent.width; height: Theme.px(22); values: Stats.gpuHist; max: 1; color: statsCard.heat(Stats.gpuTemp) === Theme.pillText ? Theme.primary : statsCard.heat(Stats.gpuTemp) }
                Line { k: "VRAM"; v: (Stats.vramUsed / 1024).toFixed(1) + " / " + (Stats.vramTotal / 1024).toFixed(0) + " GB"; frac: Stats.vram
                    tint: Stats.vram >= 0.9 ? Theme.error : Stats.vram >= 0.75 ? Theme.warn : Theme.pillText }
                Line { k: "RAM"; v: Stats.ramUsedGb.toFixed(1) + " / " + Stats.ramTotalGb.toFixed(0) + " GB"; frac: Stats.ram }
                Line { k: "NET  ↓ " + Stats.fmtRate(Stats.down) + "/s"; v: "↑ " + Stats.fmtRate(Stats.up) + "/s" }
                Item {
                    width: parent.width; height: Theme.px(24)
                    Sparkline { anchors.fill: parent; values: Stats.downHist; color: Theme.primary }
                    Sparkline { anchors.fill: parent; values: Stats.upHist; max: Math.max(1, ...Stats.downHist, ...Stats.upHist); color: Theme.pillDim; lineWidth: 1 }
                }
                Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                Item {
                    visible: Stats.hasWeather
                    width: parent.width; height: Theme.px(60)
                    WeatherArt { id: wart; anchors.verticalCenter: parent.verticalCenter; code: Stats.code; day: Stats.isDay }
                    Column {
                        anchors { left: wart.right; leftMargin: Theme.px(10); right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(2)
                        Text { text: Math.round(Stats.tempF) + Stats.unit + "  " + Stats.weatherText(Stats.code); color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
                        Text { text: Stats.place + "  ·  feels " + Math.round(Stats.feelsF) + "°"; color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                        Text { text: "H " + Math.round(Stats.hiF) + "°   L " + Math.round(Stats.loF) + "°"; color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    }
                }
            }
        }
    }
}
