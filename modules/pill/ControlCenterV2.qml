import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import qs.core
import qs.components
import qs.services

// Control center, second layout (Settings → Pill → Control center layout; "Classic" keeps the old bento page).
//   attention banner (crash / failed routine / failed units, only when there is something)
//   profile header
//   left: now playing · system · weather        right: six toggle chips · three vertical sliders + output picker
//   bottom: eight icon buttons (label on hover)
// Same host contract as ControlCenter.qml: active / done() / hostScreen / hostWinY; mode stays "control".
FocusScope {
    id: root
    property bool active: false
    signal done()
    property var hostScreen: null
    property real hostWinY: 0
    implicitWidth: Theme.px(740)
    implicitHeight: col.implicitHeight + Theme.px(28)
    onActiveChanged: if (active) { forceActiveFocus(); Net.refresh(); Usage.refresh(); appearAnim.stop(); appear = 0; appearAnim.start() }
    Keys.onEscapePressed: done()

    readonly property bool lq: Config.s.ccLiquid && Theme.skin !== "brutal"
    readonly property real gap: Theme.px(10)
    property real appear: 0
    NumberAnimation { id: appearAnim; target: root; property: "appear"; from: 0; to: 1; duration: Motion.ms(700); easing.type: Easing.Linear }
    function rise(i) { const x = Math.max(0, Math.min(1, root.appear * 1.7 - i * 0.14)); return 1 - Math.pow(1 - x, 3) }

    // ---- building blocks ----
    component Card: Rectangle {
        id: card
        property bool hot: false
        property bool hov: false
        clip: true
        radius: root.lq ? Theme.px(24) : Theme.px(20)
        color: root.lq ? "transparent" : (hot ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.88) : Theme.pitchCard)
        border.width: 1
        border.color: hot ? "transparent" : Theme.wash(root.lq ? (hov ? 0.28 : 0.18) : 0.06)
        Behavior on color { ColorAnimation { duration: Motion.hover } }
        FrostFill { visible: root.lq; radius: card.radius; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.appear
            tint: Theme.pitchBase; tintAlpha: card.hot ? 0.3 : (card.hov ? 0.46 : 0.52) }
        Rectangle { visible: root.lq && card.hot; anchors.fill: parent; anchors.margins: 1; radius: Math.max(0, card.radius - 1)
            color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.82) }
        Rectangle { visible: root.lq; anchors.fill: parent; anchors.margins: 1; radius: Math.max(0, card.radius - 1)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.wash(card.hot ? 0.16 : 0.10) }
                GradientStop { position: 0.45; color: Theme.wash(0.015) }
                GradientStop { position: 1.0; color: "transparent" }
            } }
        SkinFx { radius: card.radius }
    }
    component Cap: Text {
        color: Theme.pillDim
        font { family: Theme.fontMono; pixelSize: Theme.px(10); letterSpacing: Theme.px(1); capitalization: Font.AllUppercase }
    }

    // a toggle chip: round glyph badge, name, state; filled with the accent while on; the little arrow opens its detail panel
    component Chip: MouseArea {
        id: chip
        property string glyph: ""
        property string label: ""
        property string value: ""
        property bool on: false
        property bool hasMore: false
        signal more()
        width: (parent.width - root.gap * 2) / 3; height: Theme.px(78)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Card { anchors.fill: parent; hot: chip.on; hov: chip.containsMouse
            transform: Scale { origin.x: width / 2; origin.y: height / 2
                xScale: chip.pressed ? 0.96 : (chip.containsMouse ? 1.015 : 1); yScale: xScale
                Behavior on xScale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } } } }
        Rectangle { x: Theme.px(12); y: Theme.px(10); width: Theme.px(30); height: width; radius: width / 2
            color: chip.on ? Qt.rgba(0, 0, 0, 0.18) : Theme.wash(0.10)
            Glyph { anchors.centerIn: parent; text: chip.glyph; size: Theme.px(13); color: chip.on ? Theme.pitchBase : Theme.pillText } }
        Column { x: Theme.px(12); anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.px(9); width: parent.width - Theme.px(24)
            Text { width: parent.width; elide: Text.ElideRight; text: chip.label; color: chip.on ? Theme.pitchBase : Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium } }
            Text { width: parent.width; elide: Text.ElideRight; text: chip.value; color: chip.on ? Qt.rgba(0, 0, 0, 0.55) : Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
        MouseArea { visible: chip.hasMore; anchors { right: parent.right; top: parent.top } width: Theme.px(34); height: Theme.px(34); cursorShape: Qt.PointingHandCursor
            onClicked: chip.more()
            Glyph { anchors.centerIn: parent; text: "\uf054"; size: Theme.px(10); color: chip.on ? Qt.rgba(0, 0, 0, 0.55) : Theme.pillDim } }
    }

    // a tall slider: fill rises from the bottom; drag or scroll; click the glyph to mute (where it makes sense)
    component VSlider: Item {
        id: vs
        property real value: 0
        property string glyph: ""
        property string label: ""
        property bool off: false
        signal moved(real v)
        signal glyphClicked()
        width: Theme.px(72); height: Theme.px(150) + Theme.px(22)
        Rectangle {
            id: track
            width: parent.width; height: Theme.px(150); radius: Theme.px(26); color: Theme.wash(0.10); clip: true
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(Theme.px(8), parent.height * Math.min(1, vs.value)); radius: parent.radius
                color: vs.off ? Theme.wash(0.25) : Theme.pillText; opacity: 0.94
                Behavior on height { enabled: !drag.pressed; NumberAnimation { duration: 90 } } }
            MouseArea { id: drag; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                function set(m) { vs.moved(Math.max(0, Math.min(1, 1 - m.y / track.height))) }
                onPressed: m => set(m); onPositionChanged: m => { if (pressed) set(m) }
                onWheel: w => vs.moved(Math.max(0, Math.min(1, vs.value + (w.angleDelta.y > 0 ? 0.04 : -0.04)))) }
            MouseArea { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Theme.px(40); cursorShape: Qt.PointingHandCursor
                onClicked: vs.glyphClicked()
                Glyph { anchors.centerIn: parent; text: vs.glyph; size: Theme.px(15); color: vs.value > 0.14 && !vs.off ? Theme.pitchBase : Theme.pillText } }
        }
        Text { anchors { top: track.bottom; topMargin: Theme.px(6); horizontalCenter: parent.horizontalCenter }
            text: vs.label + " " + Math.round(vs.value * 100) + "%"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); features: { "tnum": 1 } } }
    }
    component Meter: Column {
        property string k: ""
        property string v: ""
        property real frac: 0
        property color tint: Theme.primary
        width: parent.width
        spacing: Theme.px(4)
        Text { text: parent.v; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold; features: { "tnum": 1 } } }
        Rectangle { width: parent.width; height: Theme.px(4); radius: 2; color: Theme.wash(0.10)
            Rectangle { height: parent.height; radius: 2; width: parent.width * Math.max(0, Math.min(1, parent.parent.frac)); color: parent.parent.tint } }
        Text { text: parent.k; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
    }
    function heat(t) { return t >= 85 ? Theme.error : t >= 72 ? Theme.warn : Theme.primary }

    // ---- attention banner: the first thing that needs a look ----
    property string bannerSkip: ""
    readonly property var alert: {
        const now = Date.now()
        const cr = Crash.items.find(c => now - Number(c.ts) / 1000 < 86400000 && Crash.muted.indexOf(c.name) < 0)
        if (cr) return { key: "crash:" + cr.pid, text: cr.name + " crashed " + Crash.ago(cr.ts), act: "tap to diagnose", run: () => { Crash.diagnose(cr.pid); root.done() } }
        const fr = Routines.items.find(r => r.on && r.last && r.last.ok === false)
        if (fr) return { key: "routine:" + fr.id + fr.last.at, text: "Routine failed: " + fr.task.slice(0, 40), act: "tap to run again", run: () => Routines.run(fr.id) }
        if (SysHealth.failedUnits > 0) return { key: "units:" + SysHealth.failedUnits, text: SysHealth.failedUnits + " failed system unit" + (SysHealth.failedUnits > 1 ? "s" : ""), act: "tap for details", run: () => { Desk.pillState = "syshealth" } }
        return null
    }

    // ---- output picker ----
    property bool pickOpen: false
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio && n.name !== "glory_eq")
    PwObjectTracker { objects: root.sinks }
    function sinkName(n) { return (n?.description || n?.nickname || n?.name || "Output").replace(/^Pro - /, "") }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(14) }
        spacing: root.gap

        // banner
        MouseArea {
            visible: root.alert !== null && root.alert.key !== root.bannerSkip
            width: parent.width; height: visible ? Theme.px(38) : 0
            opacity: root.rise(0); cursorShape: Qt.PointingHandCursor
            onClicked: root.alert?.run()
            Rectangle { anchors.fill: parent; radius: Theme.px(16); color: Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.14)
                border { width: 1; color: Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.38) } }
            Glyph { x: Theme.px(14); anchors.verticalCenter: parent.verticalCenter; text: "\uf071"; size: Theme.px(12); color: Theme.error }
            Text { x: Theme.px(36); anchors.verticalCenter: parent.verticalCenter; color: Theme.pillText
                text: (root.alert?.text ?? "") + "   ·   " + (root.alert?.act ?? ""); font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            MouseArea { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: Theme.px(40); cursorShape: Qt.PointingHandCursor
                onClicked: root.bannerSkip = root.alert?.key ?? ""
                Glyph { anchors.centerIn: parent; text: "\uf00d"; size: Theme.px(11); color: Theme.pillDim } }
        }

        // profile header
        Card {
            id: prof
            visible: Config.s.ccProfile
            width: parent.width; height: visible ? Theme.px(92) : 0
            opacity: root.rise(0); transform: Translate { y: (1 - root.rise(0)) * Theme.px(22) }
            Image {
                anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(Theme.px(740), Theme.px(340))
                source: Wall.current.kind === "image" && Wall.current.path ? "file://" + Wall.current.path : ""; opacity: 0.5
            }
            Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.5) }
            ClippingRectangle {
                id: av; x: Theme.px(16); anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(60); height: width; radius: width / 2
                color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
                border { width: Theme.px(2); color: avHit.containsMouse ? Theme.primary : Theme.wash(0.3) }
                Image { id: avImg; anchors.fill: parent; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(200, 200)
                    source: Profile.avatar ? "file://" + Profile.avatar : "" }
                Text { anchors.centerIn: parent; visible: avImg.status !== Image.Ready; text: Profile.initial; color: Theme.primary
                    font { family: Theme.fontMono; pixelSize: Theme.px(24); weight: Font.Bold } }
                MouseArea { id: avHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Profile.pickAvatar() }
            }
            Column {
                anchors { left: av.right; leftMargin: Theme.px(14); right: pBtns.left; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                spacing: Theme.px(3)
                Text { width: parent.width; elide: Text.ElideRight; text: Profile.name; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(18); weight: Font.Bold } }
                Text { width: parent.width; elide: Text.ElideRight; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                    text: Profile.user + "@" + Profile.host + "  ·  " + Profile.uptimeText + "  ·  Hyprland " + Profile.hyprVersion }
            }
            Row {
                id: pBtns
                anchors { right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
                spacing: Theme.px(8)
                Repeater {
                    model: [{ g: "\uf023", t: "lock" }, { g: "\uf013", t: "settings" }, { g: "\uf011", t: "power" }]
                    delegate: MouseArea {
                        required property var modelData
                        width: Theme.px(34); height: width; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.t === "lock") { root.done(); Lock.lock() }
                            else if (modelData.t === "settings") Desk.pillState = "settings"
                            else { root.done(); Desk.sessionOpen = true }
                        }
                        Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.wash(parent.containsMouse ? 0.22 : 0.10); Behavior on color { ColorAnimation { duration: 120 } } }
                        Glyph { anchors.centerIn: parent; text: modelData.g; size: Theme.px(13); color: Theme.pillText }
                    }
                }
            }
        }

        // two columns
        Row {
            width: parent.width
            spacing: root.gap
            readonly property real cw: (width - root.gap) / 2

            // left: media · system · weather
            Column {
                width: parent.cw * 1.08; spacing: root.gap
                opacity: root.rise(1); transform: Translate { y: (1 - root.rise(1)) * Theme.px(22) }

                Card {
                    width: parent.width; height: Theme.px(150)
                    Cap { x: Theme.px(14); y: Theme.px(12); text: Media.active ? (Media.playing ? "Now playing" : "Paused") : "Media" }
                    ClippingRectangle {
                        id: art; x: Theme.px(14); y: Theme.px(38); width: Theme.px(88); height: width; radius: Theme.px(16); color: Theme.wash(0.06)
                        Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(220, 220) }
                        Glyph { anchors.centerIn: parent; visible: Media.art === ""; text: "\uf001"; size: Theme.px(22); color: Theme.pillDim }
                    }
                    Column {
                        anchors { left: art.right; leftMargin: Theme.px(14); right: parent.right; rightMargin: Theme.px(14); top: art.top }
                        spacing: Theme.px(2)
                        Text { width: parent.width; elide: Text.ElideRight; text: Media.active ? Media.title : "Nothing playing"; color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } }
                        Text { width: parent.width; elide: Text.ElideRight; text: Media.active ? Media.artist : ""; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                        Item { width: 1; height: Theme.px(8) }
                        Rectangle { width: parent.width; height: Theme.px(5); radius: 3; color: Theme.wash(0.12)
                            Rectangle { height: parent.height; radius: 3; color: Theme.pillText
                                width: parent.width * (Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0) }
                            MouseArea { anchors.fill: parent; anchors.margins: -Theme.px(6); onClicked: m => Media.seek(m.x / width) } }
                        Item { width: 1; height: Theme.px(8) }
                        Row {
                            spacing: Theme.px(18)
                            MouseArea { width: Theme.px(28); height: Theme.px(34); cursorShape: Qt.PointingHandCursor; onClicked: Media.previous()
                                Glyph { anchors.centerIn: parent; text: "\uf048"; size: Theme.px(14); color: Theme.pillText } }
                            MouseArea { width: Theme.px(36); height: width; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle()
                                Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.primary }
                                Glyph { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; size: Theme.px(13); color: Theme.pitchBase } }
                            MouseArea { width: Theme.px(28); height: Theme.px(34); cursorShape: Qt.PointingHandCursor; onClicked: Media.next()
                                Glyph { anchors.centerIn: parent; text: "\uf051"; size: Theme.px(14); color: Theme.pillText } }
                        }
                    }
                }

                Card {
                    width: parent.width; height: sysGrid.implicitHeight + Theme.px(42)
                    Cap { x: Theme.px(14); y: Theme.px(12); text: "System" }
                    Grid {
                        id: sysGrid
                        x: Theme.px(14); y: Theme.px(32); width: parent.width - Theme.px(28)
                        columns: 2; columnSpacing: Theme.px(16); rowSpacing: Theme.px(10)
                        readonly property real cw: (width - columnSpacing) / 2
                        Meter { width: sysGrid.cw; v: Math.round(Stats.cpu * 100) + "%"; k: "CPU " + Math.round(Stats.cpuTemp) + "°"; frac: Stats.cpu; tint: root.heat(Stats.cpuTemp) }
                        Meter { width: sysGrid.cw; v: Math.round(Stats.gpu * 100) + "%"; k: "GPU " + Math.round(Stats.gpuTemp) + "°"; frac: Stats.gpu; tint: root.heat(Stats.gpuTemp) }
                        Meter { width: sysGrid.cw; v: (Stats.vramUsed / 1024).toFixed(1) + " / " + (Stats.vramTotal / 1024).toFixed(0) + "G"; k: "VRAM"; frac: Stats.vram
                            tint: Stats.vram >= 0.9 ? Theme.error : Stats.vram >= 0.75 ? Theme.warn : Theme.primary }
                        Meter { width: sysGrid.cw; v: Stats.ramUsedGb.toFixed(1) + " / " + Stats.ramTotalGb.toFixed(0) + "G"; k: "RAM"; frac: Stats.ramTotalGb > 0 ? Stats.ramUsedGb / Stats.ramTotalGb : 0 }
                    }
                }

                Card {
                    width: parent.width; height: Theme.px(88)
                    Cap { x: Theme.px(14); y: Theme.px(12); text: "Weather" + (Stats.place ? "  ·  " + Stats.place : "") }
                    WeatherArt { id: wxArt; x: Theme.px(12); y: Theme.px(30); code: Stats.code; day: Stats.isDay }
                    Row {
                        anchors { left: wxArt.right; leftMargin: Theme.px(10); verticalCenter: wxArt.verticalCenter }
                        spacing: Theme.px(12)
                        Text { text: Stats.hasWeather ? Math.round(Stats.tempF) + "°" : "—"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(26); weight: Font.Bold } }
                        Text { visible: Stats.hasWeather; anchors.verticalCenter: parent.verticalCenter; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                            text: "feels " + Math.round(Stats.feelsF) + "°\nhigh " + Math.round(Stats.hiF) + "° / low " + Math.round(Stats.loF) + "°" }
                    }
                }
            }

            // right: chips · levels
            Column {
                width: parent.cw * 0.92; spacing: root.gap
                opacity: root.rise(2); transform: Translate { y: (1 - root.rise(2)) * Theme.px(22) }

                Grid {
                    width: parent.width; columns: 3; spacing: root.gap
                    Chip { glyph: Net.glyph; label: Net.kind === "wifi" ? "Wi-Fi" : "Network"; value: Net.kind === "" ? "Offline" : (Net.kind === "ethernet" ? "Wired" : Net.name); on: Net.kind !== ""
                        hasMore: true; onClicked: Net.toggleWifi(); onMore: Desk.pillState = "net" }
                    Chip { glyph: "\uf293"; label: "Bluetooth"; value: Net.btOn ? "On" : "Off"; on: Net.btOn; hasMore: true; onClicked: Net.toggleBt(); onMore: Desk.pillState = "net" }
                    Chip { glyph: Desk.dnd ? "\uf1f6" : "\uf0f3"; label: "DND"; value: Desk.dnd ? "Silent" : "Off"; on: Desk.dnd; onClicked: Desk.setDnd(!Desk.dnd) }
                    Chip { glyph: "\uf186"; label: "Night light"; value: NightLight.active ? Config.s.nightK + " K" : "Off"; on: NightLight.active; onClicked: NightLight.toggle() }
                    Chip { glyph: "\uf0f4"; label: "Stay awake"; value: Caffeine.on ? "On" : "Off"; on: Caffeine.on; onClicked: Caffeine.toggle() }
                    Chip { glyph: "\uf108"; label: "Screensaver"; value: Config.s.screensaverMin > 0 ? Config.s.screensaverMin + " min" : "Off"; on: Config.s.screensaverMin > 0; onClicked: Toggles.flip("saver") }
                }

                Card {
                    width: parent.width; height: lvl.implicitHeight + Theme.px(34) + (showOut ? Theme.px(34) + Theme.px(22) + (root.pickOpen ? pick.height + root.gap : 0) : Theme.px(12))
                    readonly property bool showOut: !Config.s.mixer           // the mixer row below already has an output picker
                    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Cap { x: Theme.px(14); y: Theme.px(12); text: "Levels" }
                    Row {
                        id: lvl
                        x: Theme.px(14); y: Theme.px(34); width: parent.width - Theme.px(28)
                        readonly property real sw: Theme.px(72)
                        spacing: (width - sw * 3) / 2
                        VSlider { value: Audio.volume; glyph: Audio.muted ? "\uf6a9" : "\uf028"; label: "Vol"; off: Audio.muted; onMoved: v => Audio.set(v); onGlyphClicked: Audio.toggleMute() }
                        VSlider { value: Audio.micVolume; glyph: Audio.micMuted ? "\uf131" : "\uf130"; label: "Mic"; off: Audio.micMuted; onMoved: v => Audio.setMic(v); onGlyphClicked: Audio.toggleMic() }
                        VSlider { value: Brightness.value; glyph: "\uf185"; label: "Lux"; visible: Brightness.available || true; onMoved: v => Brightness.set(v) }
                    }
                    MouseArea {
                        id: outBtn
                        visible: parent.showOut
                        x: Theme.px(14); y: lvl.y + lvl.implicitHeight + Theme.px(8); width: parent.width - Theme.px(28); height: Theme.px(34)
                        cursorShape: Qt.PointingHandCursor; hoverEnabled: true
                        onClicked: root.pickOpen = !root.pickOpen
                        Rectangle { anchors.fill: parent; radius: Theme.px(14); color: Theme.wash(outBtn.containsMouse ? 0.12 : 0.07) }
                        Glyph { x: Theme.px(12); anchors.verticalCenter: parent.verticalCenter; text: "\uf028"; size: Theme.px(11); color: Theme.pillDim }
                        Text { x: Theme.px(32); anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.px(90); elide: Text.ElideRight
                            text: root.sinkName(Audio.sink); color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                        Text { anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter } text: root.pickOpen ? "close" : "change ›"; color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    }
                    Column {
                        id: pick
                        visible: root.pickOpen && parent.showOut
                        x: Theme.px(14); y: outBtn.y + outBtn.height + root.gap; width: parent.width - Theme.px(28); spacing: Theme.px(4)
                        Repeater {
                            model: root.sinks
                            delegate: MouseArea {
                                required property var modelData
                                width: pick.width; height: Theme.px(30); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { Audio.setSink(modelData); root.pickOpen = false }
                                Rectangle { anchors.fill: parent; radius: Theme.px(12); color: modelData.id === Audio.sink?.id ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Theme.wash(parent.containsMouse ? 0.1 : 0.04) }
                                Text { x: Theme.px(12); anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.px(24); elide: Text.ElideRight
                                    text: root.sinkName(modelData); color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                            }
                        }
                    }
                }
            }
        }

        // per-app volumes (the existing mixer), only if enabled in Settings
        Mixer { visible: Config.s.mixer; width: parent.width; glass: root.lq; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.appear; opacity: root.rise(3) }

        // icon dock
        Grid {
            width: parent.width; columns: 8; spacing: root.gap
            opacity: root.rise(3); transform: Translate { y: (1 - root.rise(3)) * Theme.px(22) }
            readonly property real iw: (width - spacing * 7) / 8
            Repeater {
                model: [
                    { g: "\uf03e", l: "Wallpaper", f: () => { root.done(); Desk.pickerOpen = true } },
                    { g: "\uf00a", l: "Overview", f: () => { root.done(); Desk.overviewOpen = true } },
                    { g: "\uf249", l: "Notes", f: () => { Desk.pillState = "notes" } },
                    { g: "\uf187", l: "Shelf", f: () => { Desk.pillState = "shelf" } },
                    { g: "\uf0ea", l: "Clipboard", f: () => { Desk.pillState = "clips" } },
                    { g: "\uf27a", l: "Ask", f: () => { Desk.pillState = "ask" } },
                    { g: "\uf001", l: "Shazam", f: () => { root.done(); Recognize.start() } },
                    { g: "\uf108", l: "Displays", f: () => { Desk.pillState = "monitors" } }
                ]
                delegate: MouseArea {
                    id: ib
                    required property var modelData
                    width: parent.iw; height: Theme.px(46); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: modelData.f()
                    Card { anchors.fill: parent; radius: Theme.px(16); hov: ib.containsMouse }
                    Glyph { anchors.centerIn: parent; text: modelData.g; size: Theme.px(16); color: Theme.pillText }
                    Rectangle {
                        visible: ib.containsMouse; anchors { bottom: parent.top; bottomMargin: Theme.px(6); horizontalCenter: parent.horizontalCenter }
                        width: tipT.implicitWidth + Theme.px(16); height: Theme.px(22); radius: height / 2; color: Qt.rgba(0, 0, 0, 0.85); z: 10
                        Text { id: tipT; anchors.centerIn: parent; text: ib.modelData.l; color: "white"; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    }
                }
            }
        }
    }
}
