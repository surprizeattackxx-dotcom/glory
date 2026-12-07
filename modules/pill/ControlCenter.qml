import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Control-center state of the pill, as a bento grid of tiles (look after sudarshanmg/liquid-glass's
// Control Center, MIT): status tiles · media + quick controls · system + weather · shortcuts.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(680)
    implicitHeight: col.implicitHeight + Theme.px(32)
    onActiveChanged: if (active) { forceActiveFocus(); Net.refresh(); appearAnim.stop(); appear = 0; appearAnim.start() }
    Keys.onEscapePressed: done()

    // the tiles rise in one after another when it opens
    property real appear: 0
    NumberAnimation { id: appearAnim; target: root; property: "appear"; from: 0; to: 1; duration: Motion.ms(900); easing.type: Easing.Linear }
    function ease(i) { const x = Math.max(0, Math.min(1, root.appear * 1.7 - i * 0.14)); return 1 - Math.pow(1 - x, 3) }
    function rise(i) { return lively ? ease(i) : 1 }

    readonly property real gap: lq ? Theme.px(11) : Theme.px(8)
    readonly property real fullW: col.width
    function cols(n) { return (fullW - gap * (n - 1)) / n }

    // ---- tile pieces ----
    // Liquid look (iOS Liquid Glass Control Center): no slab behind, every tile is its own frosted
    // glass capsule with specular bevel, diagonal glass sheen, inner highlight, and prism edge light.
    readonly property bool lq: Config.s.ccLiquid && Theme.skin !== "block"
    // the lighter touches that keep the classic look: springy press, bead sliders, rising entrance, a faint sheen
    readonly property bool lively: Config.s.ccLively || lq
    property var hostScreen: null          // set by the pill: lets the edge light find the cursor
    property real hostWinY: 0
    component Tile: Rectangle {
        id: tile
        property bool hot: false
        property bool lift: false          // hovered / pressed: the card swells
        clip: true
        radius: root.lq ? Theme.px(24) : (Theme.skin === "block" ? Theme.px(8) : Theme.px(16))
        // the frosted fill below carries the colour in the liquid look
        readonly property color glassTint: Theme.pitchBase
        color: root.lq ? "transparent"
                       : (hot ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.20) : Theme.pitchCard)
        border.width: root.lq ? 1.2 : 1
        border.color: root.lq ? Qt.rgba(1, 1, 1, hot ? 0.38 : (lift ? 0.28 : 0.18))
                              : (hot ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35) : Qt.rgba(1, 1, 1, 0.05))
        Behavior on color { ColorAnimation { duration: Motion.hover } }
        Behavior on border.color { ColorAnimation { duration: Motion.hover } }
        FrostFill { visible: root.lq; radius: tile.radius; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.appear
            tint: tile.glassTint; tintAlpha: tile.hot ? 0.42 : (tile.lift ? 0.46 : 0.52) }
        // an active tile glows from within: accent light pooled at the top, fading into the glass
        Rectangle {
            visible: root.lq && tile.hot
            anchors.fill: parent; anchors.margins: 1; radius: Math.max(0, tile.radius - 1)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.40) }
                GradientStop { position: 1; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16) }
            }
        }
        // iOS Liquid Glass diagonal specular sheen + bottom refraction bounce
        Rectangle {
            visible: root.lively
            anchors.fill: parent; anchors.margins: 1
            radius: Math.max(0, tile.radius - 1)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.lq ? (tile.hot ? 0.22 : 0.14) : (tile.hot ? 0.09 : 0.04)) }
                GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, root.lq ? 0.02 : 0.0) }
                GradientStop { position: 0.85; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, root.lq ? 0.07 : 0.0) }
            }
        }
        // Crisp inner glass rim bevel
        Rectangle {
            visible: root.lq
            anchors.fill: parent; anchors.margins: 1.5
            radius: Math.max(0, tile.radius - 1.5)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, tile.hot ? 0.16 : 0.08)
        }
        ChromeEdge { visible: root.lq && Config.s.edgeLight; radius: tile.radius; screen: root.hostScreen; windowY: root.hostWinY; restIntensity: tile.hot ? 0.62 : 0.36; bandScale: 0.75 }
        HoloHud { brackets: true; bracketLen: Theme.px(8); intensity: tile.hot ? 0.8 : 0.45 }
    }
    component Head: Row {
        property string glyph: ""
        property string text: ""
        spacing: Theme.px(8)
        Glyph { text: parent.glyph; size: Theme.px(11); color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter }
        Text { text: parent.text; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
            font { family: Theme.fontMono; pixelSize: Theme.px(10); letterSpacing: Theme.px(1); capitalization: Font.AllUppercase } }
    }
    // status tile: round glyph badge, small label, value; click toggles
    component Status: MouseArea {
        id: st
        property string glyph: ""
        property string label: ""
        property string value: ""
        property bool on: false
        width: root.cols(4); height: root.lq ? Theme.px(58) : Theme.px(56)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Tile { id: stT; anchors.fill: parent; hot: st.on; lift: st.containsMouse; radius: root.lq ? height / 2 : (Theme.skin === "block" ? Theme.px(8) : Theme.px(16))
            // liquid squash: pressing flattens and widens the card, letting go springs it back
            transform: Scale { origin.x: stT.width / 2; origin.y: stT.height / 2
                xScale: root.lively ? (st.pressed ? 1.035 : (st.containsMouse ? 1.015 : 1)) : (st.pressed ? 0.97 : 1)
                yScale: root.lively ? (st.pressed ? 0.93 : (st.containsMouse ? 1.015 : 1)) : (st.pressed ? 0.97 : 1)
                Behavior on xScale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } }
                Behavior on yScale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } } } }
        Row {
            anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
            spacing: Theme.px(10)
            Rectangle {
                width: root.lq ? Theme.px(36) : Theme.px(30); height: width; radius: width / 2
                color: st.on ? (root.lq ? Qt.rgba(1, 1, 1, 0.92) : Theme.primary) : Qt.rgba(1, 1, 1, st.containsMouse ? 0.16 : 0.10)
                border.width: root.lq ? 1 : 0; border.color: Qt.rgba(1, 1, 1, st.on ? 0.6 : 0.16)
                anchors.verticalCenter: parent.verticalCenter
                Glyph { anchors.centerIn: parent; text: st.glyph; size: root.lq ? Theme.px(13) : Theme.px(12); color: st.on ? Theme.inkOnPrimary : Theme.pillText }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: st.width - Theme.px(68)
                Text { text: st.label; color: root.lq && st.on ? Qt.rgba(1, 1, 1, 0.85) : Theme.pillDim; font { family: root.lq ? Theme.fontText : Theme.fontMono; pixelSize: Theme.px(10); weight: root.lq ? Font.Medium : Font.Normal } }
                Text { width: parent.width; elide: Text.ElideRight; text: st.value; color: Theme.pillText
                    font { family: root.lq ? Theme.fontText : Theme.fontMono; pixelSize: Theme.px(12.5); weight: Font.DemiBold } }
            }
        }
    }
    // shortcut tile: glyph + title + hint
    component Short: MouseArea {
        id: sh
        property string glyph: ""
        property string title: ""
        property string hint: ""
        width: root.cols(4); height: Theme.px(46)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Tile { id: shT; anchors.fill: parent; lift: sh.containsMouse
            color: root.lq ? "transparent" : Qt.rgba(Theme.pitchCard.r, Theme.pitchCard.g, Theme.pitchCard.b, sh.containsMouse ? Math.min(1, Theme.pitchCard.a * 1.8) : Theme.pitchCard.a)
            transform: Scale { origin.x: shT.width / 2; origin.y: shT.height / 2
                xScale: root.lively ? (sh.pressed ? 1.04 : (sh.containsMouse ? 1.015 : 1)) : 1
                yScale: root.lively ? (sh.pressed ? 0.9 : (sh.containsMouse ? 1.015 : 1)) : 1
                Behavior on xScale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } }
                Behavior on yScale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } } } }
        Row {
            anchors { left: parent.left; right: parent.right; leftMargin: Theme.px(10); rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
            spacing: Theme.px(9)
            Rectangle {
                width: root.lq ? Theme.px(28) : Theme.px(18); height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: root.lq ? Qt.rgba(1, 1, 1, sh.containsMouse ? 0.18 : 0.10) : "transparent"
                border.width: root.lq ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.14)
                Glyph { anchors.centerIn: parent; text: sh.glyph; size: Theme.px(12); color: sh.containsMouse ? Theme.primary : Theme.pillText }
            }
            Column {
                width: parent.width - (root.lq ? Theme.px(37) : Theme.px(27))
                anchors.verticalCenter: parent.verticalCenter
                Text { width: parent.width; elide: Text.ElideRight; text: sh.title; color: Theme.pillText; font { family: root.lq ? Theme.fontText : Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium } }
                Text { width: parent.width; elide: Text.ElideRight; text: sh.hint; visible: text !== ""; color: Theme.pillDim; font { family: root.lq ? Theme.fontText : Theme.fontMono; pixelSize: Theme.px(9.5) } }
            }
        }
    }
    component Slider: Item {
        id: s
        property string glyph: ""
        property real value: 0
        property real w: 100
        signal moved(real v)
        width: w
        height: root.lq ? Theme.px(28) : Theme.px(20)

        // ---- iOS Liquid Glass capsule slider ----
        ClippingRectangle {
            visible: root.lq
            anchors.fill: parent
            radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.12)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, smLq.pressed ? 0.36 : 0.18)
            scale: smLq.pressed ? 1.025 : 1.0
            Behavior on scale { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.002 } }

            Rectangle {
                height: parent.height
                width: Math.max(parent.height * 0.85, parent.width * Math.min(1, Math.max(0, s.value)))
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.88)
                Behavior on width { enabled: !smLq.pressed; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                // Gloss highlight along top of liquid fill
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
                    height: parent.height * 0.45; radius: height / 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.45) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }
            Glyph {
                x: Theme.px(10); anchors.verticalCenter: parent.verticalCenter
                text: s.glyph; size: Theme.px(12)
                color: Theme.inkOnPrimary
            }
            Text {
                anchors { right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                text: Math.round(s.value * 100) + "%"
                color: s.value > 0.82 ? Theme.inkOnPrimary : Theme.pillText
                opacity: 0.85
                font { family: Theme.fontText; pixelSize: Theme.px(10); weight: Font.DemiBold; features: { "tnum": 1 } }
            }
            MouseArea {
                id: smLq; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onPressed: m => s.moved(Math.max(0, Math.min(1, m.x / width)))
                onPositionChanged: m => { if (pressed) s.moved(Math.max(0, Math.min(1, m.x / width))) }
                onWheel: w => s.moved(Math.max(0, Math.min(1, s.value + (w.angleDelta.y > 0 ? 0.03 : -0.03))))
            }
        }

        // ---- Classic slider ----
        Row {
            visible: !root.lq
            anchors.fill: parent
            spacing: Theme.px(10)
            Glyph { text: s.glyph; size: Theme.px(12); color: Theme.pillDim; width: Theme.px(16); anchors.verticalCenter: parent.verticalCenter }
            Item {
                width: s.w - Theme.px(66); height: Theme.px(20)
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } height: Theme.px(4); radius: height / 2; color: Qt.rgba(1, 1, 1, 0.12)
                    Rectangle { height: parent.height; radius: height / 2; width: parent.width * Math.min(1, s.value); color: Theme.pillText } }
                Rectangle { id: bead
                    x: parent.width * Math.min(1, s.value) - width / 2; anchors.verticalCenter: parent.verticalCenter
                    width: root.lively ? Theme.px(18) : Theme.px(14); height: width; radius: width / 2
                    color: Theme.pillText
                    border.width: 2; border.color: Theme.pitch
                    scale: root.lively && sm.pressed ? 1.25 : 1
                    Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } } }
                MouseArea { id: sm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onPressed: m => s.moved(Math.max(0, Math.min(1, m.x / width)))
                    onPositionChanged: m => { if (pressed) s.moved(Math.max(0, Math.min(1, m.x / width))) }
                    onWheel: w => s.moved(Math.max(0, Math.min(1, s.value + (w.angleDelta.y > 0 ? 0.03 : -0.03)))) }
            }
            Text { text: Math.round(s.value * 100); color: Theme.pillDim; width: Theme.px(30); horizontalAlignment: Text.AlignRight
                font { family: Theme.fontMono; pixelSize: Theme.px(10); features: { "tnum": 1 } }
                anchors.verticalCenter: parent.verticalCenter }
        }
    }
    component Meter: Column {
        property string k: ""
        property string v: ""
        property real frac: 0
        property var hist: []
        property color tint: Theme.primary
        width: parent.width
        spacing: Theme.px(3)
        Item { width: parent.width; height: Theme.px(14)
            Text { text: parent.parent.k; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
            Text { anchors.right: parent.right; text: parent.parent.v; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(10); features: { "tnum": 1 } } } }
        Sparkline { visible: parent.hist.length > 1; width: parent.width; height: Theme.px(18); values: parent.hist; max: 1; color: parent.tint }
        Rectangle { visible: parent.hist.length <= 1; width: parent.width; height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.10)
            Rectangle { height: parent.height; radius: 2; width: parent.width * Math.min(1, parent.parent.frac); color: parent.parent.tint } }
    }
    function heat(t) { return t >= 85 ? Theme.error : t >= 72 ? Theme.warn : Theme.primary }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(14) }
        spacing: root.gap

        // ---- status ----
        // ---- profile (idea: Noctalia's Home tab): avatar · name · user@host · uptime · versions, over a dimmed wallpaper ----
        Tile {
            id: profCard
            visible: Config.s.ccProfile
            width: parent.width; height: Config.s.ccProfile ? Theme.px(104) : 0
            opacity: root.rise(0); transform: Translate { y: (1 - root.rise(0)) * Theme.px(26) }
            Image {
                anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(Theme.px(680), Theme.px(380))
                source: Wall.current.kind === "image" && Wall.current.path ? "file://" + Wall.current.path : ""
                opacity: 0.55
            }
            Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55) }
            ClippingRectangle {
                id: avBox
                x: Theme.px(18); anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(72); height: width; radius: width / 2
                color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
                border { width: Theme.px(2); color: avHit.containsMouse ? Theme.primary : Theme.wash(0.3) }
                Image { id: avImg; anchors.fill: parent; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(220, 220)
                    source: Profile.avatar ? "file://" + Profile.avatar : "" }
                Text { anchors.centerIn: parent; visible: avImg.status !== Image.Ready; text: Profile.initial; color: Theme.primary
                    font { family: Theme.fontMono; pixelSize: Theme.px(30); weight: Font.Bold } }
                MouseArea { id: avHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Profile.pickAvatar() }
                Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.45); opacity: avHit.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 120 } }
                    Text { anchors.centerIn: parent; text: "change"; color: "white"; font { family: Theme.fontMono; pixelSize: Theme.px(10) } } }
            }
            Column {
                anchors { left: avBox.right; leftMargin: Theme.px(16); right: pBtns.left; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                spacing: Theme.px(3)
                Text { width: parent.width; elide: Text.ElideRight; text: Profile.name; color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(20); weight: Font.Bold } }
                Text { width: parent.width; elide: Text.ElideRight; text: Profile.user + "@" + Profile.host; color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                Text { width: parent.width; elide: Text.ElideRight; text: Profile.uptimeText + "   ·   Hyprland " + Profile.hyprVersion; color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
            }
            Row {
                id: pBtns
                anchors { right: parent.right; rightMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
                spacing: Theme.px(8)
                Repeater {
                    model: [{ g: "\uf023", t: "lock" }, { g: "\uf013", t: "settings" }, { g: "\uf011", t: "power" }]
                    delegate: MouseArea {
                        required property var modelData
                        width: Theme.px(36); height: width; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.t === "lock") { root.done(); Lock.lock() }
                            else if (modelData.t === "settings") Desk.pillState = "settings"
                            else { root.done(); Desk.sessionOpen = true }
                        }
                        Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.wash(parent.containsMouse ? 0.22 : 0.10); Behavior on color { ColorAnimation { duration: 120 } } }
                        Glyph { anchors.centerIn: parent; text: modelData.g; size: Theme.px(14); color: Theme.pillText }
                    }
                }
            }
        }

        Row {
            opacity: root.rise(0); transform: Translate { y: (1 - root.rise(0)) * Theme.px(26) }
            spacing: root.gap
            Status { glyph: Net.glyph; label: Net.kind === "wifi" ? "Wi-Fi" : "Network"; value: Net.label; on: Net.kind !== ""; onClicked: Net.toggleWifi() }
            Status { glyph: "\uf293"; label: "Bluetooth"; value: Net.btOn ? "On" : "Off"; on: Net.btOn; onClicked: Net.toggleBt() }
            Status { glyph: Audio.muted ? "\uf6a9" : "\uf028"; label: "Sound"; value: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"; on: !Audio.muted; onClicked: Audio.toggleMute() }
            Status { glyph: Desk.dnd ? "\uf1f6" : "\uf0f3"; label: "Notifications"; value: Desk.dnd ? "Silent" : "On"; on: Desk.dnd; onClicked: Desk.setDnd(!Desk.dnd) }
        }

        // ---- media | quick controls ----
        Row {
            opacity: root.rise(1); transform: Translate { y: (1 - root.rise(1)) * Theme.px(26) }
            spacing: root.gap
            Tile {
                id: mediaTile
                width: root.cols(5) * 3 + root.gap * 2; height: root.lq ? Theme.px(186) : Theme.px(164)
                Head { x: Theme.px(14); y: Theme.px(12); glyph: "\uf001"; text: Media.active ? (Media.playing ? "Now playing" : "Paused") : "Media" }
                Row {
                    x: Theme.px(14); y: Theme.px(36)
                    width: parent.width - Theme.px(28)
                    spacing: Theme.px(12)
                    ClippingRectangle {
                        width: Theme.px(62); height: width; radius: Theme.px(10); color: Qt.rgba(1, 1, 1, 0.06)
                        Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(160, 160) }
                        Glyph { anchors.centerIn: parent; text: "\uf001"; size: Theme.px(18); visible: Media.art === ""; color: Theme.pillDim }
                    }
                    Column {
                        width: parent.width - Theme.px(74)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(2)
                        Text { width: parent.width; elide: Text.ElideRight; text: Media.active ? Media.title : "Nothing playing"; color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
                        Text { width: parent.width; elide: Text.ElideRight; text: Media.artist; visible: text !== ""; color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                        Row {
                            visible: Media.active
                            spacing: Theme.px(4); topPadding: Theme.px(4)
                            Hoverable { width: Theme.px(30); height: width; hoverScale: 1.1; onClicked: Media.previous(); Glyph { anchors.centerIn: parent; text: "\uf048"; size: Theme.px(11); color: Theme.pillText } }
                            Hoverable { width: Theme.px(30); height: width; hoverScale: 1.1; onClicked: Media.toggle()
                                Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.pillText }
                                Glyph { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; size: Theme.px(10); color: Theme.pitch } }
                            Hoverable { width: Theme.px(30); height: width; hoverScale: 1.1; onClicked: Media.next(); Glyph { anchors.centerIn: parent; text: "\uf051"; size: Theme.px(11); color: Theme.pillText } }
                        }
                    }
                }
                // progress (wavy when that's on)
                Item {
                    visible: Media.active
                    x: Theme.px(14); width: parent.width - Theme.px(28); height: Theme.px(16)
                    anchors { bottom: parent.bottom; bottomMargin: Theme.px(10) }
                    readonly property real frac: Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0
                    WavyProgress { anchors.fill: parent; visible: Config.s.wavy; line: true; music: true; progress: parent.frac
                        stroke: Theme.px(3); amp: Theme.px(2.5); waves: Theme.px(30); fill: Theme.pillText; track: Qt.rgba(1, 1, 1, 0.14) }
                    Rectangle { visible: !Config.s.wavy; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.12)
                        Rectangle { height: parent.height; radius: 2; width: parent.width * parent.parent.frac; color: Theme.pillText } }
                    MouseArea { anchors.fill: parent; enabled: Media.canSeek; cursorShape: Qt.PointingHandCursor; onClicked: m => Media.seek(m.x / width) }
                }
            }
            Tile {
                width: root.cols(5) * 2 + root.gap; height: root.lq ? Theme.px(186) : Theme.px(164)
                Head { x: Theme.px(14); y: Theme.px(12); glyph: "\uf1de"; text: "Quick controls" }
                Column {
                    x: Theme.px(14); y: Theme.px(36)
                    spacing: root.lq ? Theme.px(8) : Theme.px(7)
                    Slider { w: mediaTile.parent.width - mediaTile.width - root.gap - Theme.px(28); glyph: "\uf028"; value: Audio.volume; onMoved: v => Audio.set(v) }
                    Slider { w: mediaTile.parent.width - mediaTile.width - root.gap - Theme.px(28); glyph: "\uf130"; value: Audio.micVolume; onMoved: v => Audio.setMic(v) }
                    Slider { w: mediaTile.parent.width - mediaTile.width - root.gap - Theme.px(28); glyph: "\uf185"; value: Brightness.value; onMoved: v => Brightness.set(v) }
                    Flow {
                        width: mediaTile.parent.width - mediaTile.width - root.gap - Theme.px(28)
                        spacing: Theme.px(4)
                        Repeater {
                            model: [{ t: Audio.micMuted ? "Mic off" : "Mic", on: !Audio.micMuted, f: () => Audio.toggleMic() },
                                    { t: "Game", on: Desk.gameMode, f: () => { Desk.gameForce = !Desk.gameForce } },
                                    { t: Focus.active ? "Focus " + (Focus.item ? Timers.text(Focus.item) : "") : "Focus", on: Focus.active, f: () => Focus.toggle() },
                                    { t: Power.label, on: Power.profile === "performance", f: () => Power.cycle() }]
                            delegate: MouseArea {
                                required property var modelData
                                width: chipT.implicitWidth + Theme.px(14); height: Theme.px(21)
                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.f()
                                Rectangle { anchors.fill: parent; radius: height / 2
                                    color: parent.modelData.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Qt.rgba(1, 1, 1, parent.containsMouse ? 0.10 : 0.05) }
                                Text { id: chipT; anchors.centerIn: parent; text: parent.modelData.t; color: parent.modelData.on ? Theme.primary : Theme.pillDim
                                    font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                            }
                        }
                    }
                }
            }
        }

        // ---- system | weather ----
        Row {
            opacity: root.rise(2); transform: Translate { y: (1 - root.rise(2)) * Theme.px(26) }
            spacing: root.gap
            Tile {
                width: root.cols(5) * 3 + root.gap * 2; height: sysCol.implicitHeight + Theme.px(46)
                Head { x: Theme.px(14); y: Theme.px(12); glyph: "\uf2db"; text: "System" }
                Column {
                    id: sysCol
                    x: Theme.px(14); y: Theme.px(36); width: parent.width - Theme.px(28)
                    spacing: Theme.px(6)
                    Row {
                        width: parent.width; spacing: Theme.px(14)
                        Meter { width: (parent.width - Theme.px(14)) / 2; k: "CPU " + Math.round(Stats.cpuTemp) + "°"; v: Math.round(Stats.cpu * 100) + "%"; hist: Stats.cpuHist; tint: root.heat(Stats.cpuTemp) }
                        Meter { width: (parent.width - Theme.px(14)) / 2; k: "GPU " + Math.round(Stats.gpuTemp) + "°"; v: Math.round(Stats.gpu * 100) + "%"; hist: Stats.gpuHist; tint: root.heat(Stats.gpuTemp) }
                    }
                    Row {
                        width: parent.width; spacing: Theme.px(14)
                        Meter { width: (parent.width - Theme.px(14)) / 2; k: "VRAM"; v: (Stats.vramUsed / 1024).toFixed(1) + " / " + (Stats.vramTotal / 1024).toFixed(0) + "G"; frac: Stats.vram
                            tint: Stats.vram >= 0.9 ? Theme.error : Stats.vram >= 0.75 ? Theme.warn : Theme.primary }
                        Meter { width: (parent.width - Theme.px(14)) / 2; k: "RAM"; v: Stats.ramUsedGb.toFixed(1) + " / " + Stats.ramTotalGb.toFixed(0) + "G"; frac: Stats.ram }
                    }
                    Text { text: "↓ " + Stats.fmtRate(Stats.down) + "    ↑ " + Stats.fmtRate(Stats.up); color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                }
            }
            Tile {
                width: root.cols(5) * 2 + root.gap; height: sysCol.implicitHeight + Theme.px(46)
                Head { x: Theme.px(14); y: Theme.px(12); glyph: "\uf0c2"; text: Stats.place || "Weather" }
                WeatherArt { id: wart; x: Theme.px(12); anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: Theme.px(10); code: Stats.code; day: Stats.isDay }
                Column {
                    anchors { left: wart.right; leftMargin: Theme.px(10); right: parent.right; verticalCenter: wart.verticalCenter }
                    Text { text: Stats.hasWeather ? Math.round(Stats.tempF) + Stats.unit : "—"; color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(26); weight: Font.Bold } }
                    Text { visible: Stats.hasWeather; text: "feels " + Math.round(Stats.feelsF) + "°  ·  " + Math.round(Stats.hiF) + "° / " + Math.round(Stats.loF) + "°"; color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                }
            }
        }

        Mixer { visible: Config.s.mixer; width: parent.width; glass: root.lq; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.appear; opacity: root.rise(3); transform: Translate { y: (1 - root.rise(3)) * Theme.px(26) } }

        // ---- shortcuts ----
        Grid {
            opacity: root.rise(4); transform: Translate { y: (1 - root.rise(4)) * Theme.px(26) }
            columns: 4; spacing: root.gap
            Short { glyph: "\uf03e"; title: "Wallpaper"; hint: "picker · super w"; onClicked: { root.done(); Desk.pickerOpen = true } }
            Short { glyph: "\uf00a"; title: "Overview"; hint: "all workspaces"; onClicked: { root.done(); Desk.overviewOpen = true } }
            Short { glyph: "\uf013"; title: "Settings"; hint: "GLORY"; onClicked: Desk.pillState = "settings" }
            Short { glyph: "\uf011"; title: "Power"; hint: "lock · sleep · off"; onClicked: { root.done(); Desk.sessionOpen = true } }
            Short { glyph: "\uf001"; title: "Shazam"; hint: "what's this song"; onClicked: { root.done(); Recognize.start() } }
            Short { glyph: "\uf249"; title: "Notes"; hint: Notes.open + " open"; onClicked: Desk.pillState = "notes" }
            Short { glyph: "\uf187"; title: "Shelf"; hint: "drop files"; onClicked: Desk.pillState = "shelf" }
            Short { glyph: "\uf27a"; title: "Ask"; hint: "claude"; onClicked: Desk.pillState = "ask" }
            Short { glyph: "\uf017"; title: "Screen time"; hint: ScreenTime.loaded ? ScreenTime.fmt(ScreenTime.total(0)) + " today" : "focused app"; onClicked: Desk.pillState = "screentime" }
            Short { glyph: "\uf0ea"; title: "Clipboard"; hint: Clipboard.history.length + " items"; onClicked: Desk.pillState = "clips" }
            Short { glyph: "\uf0f4"; title: "Caffeine"; hint: Caffeine.on ? "screen stays awake" : "off"; onClicked: Caffeine.toggle() }
            Short { glyph: "\uf186"; title: "Night light"; hint: NightLight.active ? Config.s.nightK + " K" : "off"; onClicked: NightLight.toggle() }
            Short { glyph: "\uf1eb"; title: "Network"; hint: "wired · wifi · bt"; onClicked: Desk.pillState = "net" }
            Short { glyph: "\uf26c"; title: "TV Remote"; hint: TvRemote.reachable ? (TvRemote.awake ? "awake" : "asleep") : "adb"; onClicked: Desk.pillState = "tv" }
            Short { glyph: "\uf293"; title: "Bluetooth"; hint: Net.btOn ? "on · paired devices" : "off"; onClicked: Desk.pillState = "net" }
            Short { glyph: "\uf108"; title: "Displays"; hint: "resolution · layout"; onClicked: Desk.pillState = "monitors" }
            Short { glyph: SysHealth.failedUnits > 0 ? "\uf071" : "\uf019"; title: "Updates"; hint: SysHealth.failedUnits > 0 ? SysHealth.failedUnits + " failed unit" : SysHealth.totalUpdates > 0 ? SysHealth.totalUpdates + " available" : "up to date"; onClicked: SysHealth.totalUpdates > 0 ? SysHealth.upgrade() : SysHealth.refresh() }
            Short { glyph: "\uf133"; title: "Calendar"; hint: Cal.events.length ? Cal.events.length + " events" : "schedule"; onClicked: Desk.pillState = "calendar" }
        }
    }
}
