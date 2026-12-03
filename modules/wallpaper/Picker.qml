import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Wallpaper picker: the pill grown into a glass panel in the middle of the screen.
//   monitor map (top right) — click screens to target them, "ws N" for just that workspace,
//                             span when 2+ are picked
//   left rail — search · Library / Wallhaven / Favourites / Recent · colour dots
//   grid — pop-out cards: the character climbs out of the card on hover (cut-out maps)
//   hover/arrows preview on the targeted screens; Enter keeps it (outline transition); Esc reverts.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // ---------------------------------------------------------------- state
    property string tab: Desk.pickerTab === "wallhaven" ? "wallhaven" : "library"   // library | wallhaven | favs | recent
    property string query: ""
    property string colorF: ""
    property int sel: 0
    readonly property var outs: Wall.outputs.map(s => s.name)
    property var targets: [Hyprland.focusedMonitor?.name ?? (Wall.outputs[0]?.name ?? "")]
    property int wsMode: -1            // >= 0: just that workspace
    property string wsMon: ""
    property bool span: false
    readonly property bool canSpan: targets.length >= 2 && wsMode < 0
    // which outputs a pick lands on
    readonly property var landing: wsMode >= 0 ? [wsMon] : targets

    function close() { Wall.preview("", []); Desk.pickerOpen = false }
    Component.onCompleted: { WallMore.reindex(); keys.forceActiveFocus(); if (tab === "wallhaven" && !Wallhaven.items.length) Wallhaven.search(true) }

    function nameOf(p) { const b = p.split("/").pop(); return b.replace(/\.[^.]+$/, "") }
    readonly property var base: tab === "favs" ? WallMore.favs.map(p => ({ kind: "image", path: p, name: nameOf(p) }))
                              : tab === "recent" ? WallMore.recent.map(p => ({ kind: "image", path: p, name: nameOf(p) }))
                              : Wall.choices
    readonly property var items: {
        const q = query.toLowerCase()
        return base.filter(c => (!q || (c.name ?? "").toLowerCase().indexOf(q) >= 0)
                              && (!colorF || (c.kind === "image" && WallMore.bucketOf(c.path) === colorF)))
    }
    onItemsChanged: sel = Math.max(0, Math.min(sel, items.length - 1))
    readonly property var cur: items[sel] ?? null

    // Browsing previews on the monitor map only; the real wallpaper changes when you click / Enter.
    // (Settings → Wallpaper → "Preview on the real screens" brings back the full-screen preview.)
    readonly property string mapPreview: cur && cur.kind === "image" && tab !== "wallhaven" ? cur.path : ""
    onCurChanged: previewT.restart()
    onLandingChanged: previewT.restart()
    Timer {
        id: previewT; interval: 220
        onTriggered: {
            const c = win.cur
            if (Config.s.livePreview) Wall.preview(win.mapPreview, win.landing)
            if (c && c.kind === "image") Wall.prepare(c.path)          // pre-cut so the click is instant
        }
    }

    function apply(c) {
        if (!c) return
        if (wsMode >= 0) Wall.setWs(wsMode, c.kind === "scene" ? "scene" : c.path)
        else if (span && canSpan) Wall.apply(c, targets.length >= outs.length ? "span3" : "span2")
        else Wall.apply(c, targets.length >= outs.length ? "all" : targets)   // one synced transition
        close()
    }

    // ---------------------------------------------------------------- look pieces
    // fast wheel for the grids: one row per notch, with a short glide (Qt's default flick is
    // tuned for small screens and crawls at 4K). Sits on top, takes only the wheel.
    component RowWheel: MouseArea {
        id: rw
        required property GridView view
        anchors.fill: view
        acceptedButtons: Qt.NoButton
        property real goal: 0
        function clampY(y) { return Math.max(-view.topMargin, Math.min(y, Math.max(-view.topMargin, view.contentHeight - view.height + view.bottomMargin))) }
        onWheel: w => {
            const d = w.pixelDelta.y !== 0 ? w.pixelDelta.y * 2.2 : w.angleDelta.y / 120 * view.cellHeight
            goal = clampY((glide.running ? goal : view.contentY) - d)
            glide.stop(); glide.from = view.contentY; glide.to = goal; glide.start()
        }
        NumberAnimation { id: glide; target: rw.view; property: "contentY"; duration: 200; easing.type: Easing.OutCubic }
    }
    component Chip: MouseArea {
        id: chip
        property string label: ""
        property bool on: false
        property string count: ""
        implicitWidth: Math.max(cl.implicitWidth + cc.implicitWidth + Theme.px(28), Theme.px(40)); implicitHeight: Theme.px(32)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Rectangle { anchors.fill: parent; radius: Theme.px(10)
            color: chip.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16) : Qt.rgba(1, 1, 1, chip.containsMouse ? 0.07 : 0)
            Behavior on color { ColorAnimation { duration: 120 } } }
        Text { id: cl; anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
            text: chip.label; color: chip.on ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(12) } }
        Text { id: cc; anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
            text: chip.count; color: chip.on ? Theme.primary : Theme.pillDim; opacity: 0.6; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
    }

    // a soft dim, so the panel reads without hiding the desktop
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.28)
        opacity: panel.rise
        MouseArea { anchors.fill: parent; onClicked: win.close() }
    }

    // ---------------------------------------------------------------- keys
    Item {
        id: keys
        focus: true
        Keys.onPressed: e => {
            const ctrl = e.modifiers & Qt.ControlModifier
            const cols = grid.cols
            if (e.key === Qt.Key_Escape) { if (win.query) win.query = ""; else win.close() }
            else if (e.key === Qt.Key_Left) win.sel = Math.max(0, win.sel - 1)
            else if (e.key === Qt.Key_Right) win.sel = Math.min(win.items.length - 1, win.sel + 1)
            else if (e.key === Qt.Key_Up) win.sel = Math.max(0, win.sel - cols)
            else if (e.key === Qt.Key_Down) win.sel = Math.min(win.items.length - 1, win.sel + cols)
            else if (e.key === Qt.Key_PageDown) win.sel = Math.min(win.items.length - 1, win.sel + cols * 3)
            else if (e.key === Qt.Key_PageUp) win.sel = Math.max(0, win.sel - cols * 3)
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.apply(win.cur)
            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) {
                const t = ["library", "wallhaven", "favs", "recent"]
                win.tab = t[(t.indexOf(win.tab) + (e.key === Qt.Key_Backtab ? 3 : 1)) % 4]
            }
            else if (ctrl && e.key === Qt.Key_F) { if (win.cur?.kind === "image") WallMore.toggleFav(win.cur.path) }
            else if (e.key === Qt.Key_Backspace) win.query = win.query.slice(0, -1)
            else if (!ctrl && e.text.length === 1 && /[\w\- .]/.test(e.text)) win.query += e.text
            else return
            e.accepted = true
        }
    }
    onTabChanged: { sel = 0; if (tab === "wallhaven") { whSearch.forceActiveFocus(); if (!Wallhaven.items.length) Wallhaven.search(true) } else keys.forceActiveFocus() }

    // ---------------------------------------------------------------- the panel
    Rectangle {
        id: panel
        width: Math.min(parent.width - Theme.px(120), Theme.px(1180))
        height: Math.min(parent.height - Theme.px(160), Theme.px(760))
        anchors.horizontalCenter: parent.horizontalCenter
        // rises out of the pill at the bottom edge into the middle of the screen (or stays docked above the bar when spotRise is off)
        property real rise: 0
        Component.onCompleted: rise = 1
        Behavior on rise { SpringAnimation { spring: 3.2; damping: 0.36; epsilon: 0.002 } }
        readonly property real edgeMargin: Theme.px(Config.s.frame === "off" ? 10 : Config.s.frameWidth)
        readonly property real dockY: Math.max(Theme.px(20), parent.height - height - edgeMargin - Theme.px(50))
        readonly property real targetY: Config.s.spotRise ? (parent.height - height) / 2 : dockY
        y: targetY + (1 - rise) * (parent.height - targetY)
        transform: Scale { origin.x: panel.width / 2; origin.y: panel.height; xScale: 0.4 + 0.6 * panel.rise; yScale: 0.15 + 0.85 * panel.rise }
        opacity: Math.min(1, panel.rise * 2)
        radius: Theme.skin === "block" ? Theme.px(14) : Theme.px(30)
        color: Qt.rgba(Theme.pitchBase.r, Theme.pitchBase.g, Theme.pitchBase.b, Theme.skin === "chill" || Theme.skin === "block" ? 0.9 : 0.62)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
        MouseArea { anchors.fill: parent }            // clicks on the panel don't close it
        Refraction { target: panel; screen: win.screen; source: "screen"; radius: panel.radius; strength: Theme.skin === "liquid" ? 1 : 0 }
        ChromeEdge { radius: panel.radius; screen: win.screen; restIntensity: 0.55; bandScale: 0.8 }

        // ---- header: title + monitor map ----
        Item {
            id: head
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(22) }
            height: map.height
            Column {
                anchors { left: parent.left; bottom: parent.bottom }
                spacing: Theme.px(4)
                Text { text: "Wallpaper"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(17); weight: Font.Bold } }
                Text { text: "the map shows how it'll look  ·  click or enter sets it  ·  esc closes"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10.5) } }
            }
            Column {
                anchors { right: map.left; rightMargin: Theme.px(16); bottom: parent.bottom }
                spacing: Theme.px(6)
                Text { anchors.right: parent.right; horizontalAlignment: Text.AlignRight; lineHeight: 1.3
                    text: win.wsMode >= 0 ? "only workspace " + win.wsMode + "\non " + (Desk.isViewport(win.wsMon) ? "the TV" : win.wsMon)
                        : "click screens to target them\nws badge = just that workspace"
                    color: win.wsMode >= 0 ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                Row {
                    anchors.right: parent.right
                    spacing: Theme.px(6)
                    Chip { visible: win.canSpan; label: "span"; on: win.span; onClicked: win.span = !win.span }
                    Chip { visible: win.wsMode >= 0 && Wall.wsHas(win.wsMode); label: "forget ws " + win.wsMode; onClicked: { Wall.forgetWs(win.wsMode); win.wsMode = -1 } }
                    Chip { visible: win.wsMode >= 0; label: "all of it"; onClicked: win.wsMode = -1 }
                }
            }
            // the real monitor layout, to scale
            Item {
                id: map
                anchors { right: parent.right; top: parent.top }
                readonly property var box: Wall.canvasOf(win.outs) ?? { x: 0, y: 0, w: 1, h: 1 }
                readonly property real k: Math.min(Theme.px(330) / box.w, Theme.px(118) / box.h)
                width: box.w * k; height: box.h * k
                Repeater {
                    model: Wall.outputs
                    delegate: MouseArea {
                        id: mon
                        required property var modelData
                        readonly property string nm: modelData.name
                        readonly property bool on: win.wsMode >= 0 ? win.wsMon === nm : win.targets.indexOf(nm) >= 0
                        readonly property var hm: Hyprland.monitors.values.find(m => m.name === nm)
                        readonly property int ws: hm?.activeWorkspace?.id ?? -1
                        x: (modelData.x - map.box.x) * map.k + Theme.px(2); y: (modelData.y - map.box.y) * map.k + Theme.px(2)
                        width: modelData.width * map.k - Theme.px(4); height: modelData.height * map.k - Theme.px(4)
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (win.wsMode >= 0) { win.wsMode = -1; win.targets = [nm]; return }
                            const t = win.targets.slice(), i = t.indexOf(nm)
                            if (i >= 0) { if (t.length > 1) t.splice(i, 1) } else t.push(nm)
                            win.targets = t
                        }
                        ClippingRectangle {
                            id: monRect
                            anchors.fill: parent
                            radius: Theme.px(7)
                            color: "black"
                            border.width: mon.on ? Theme.px(2) : 1
                            border.color: mon.on ? Theme.primary : Qt.rgba(1, 1, 1, 0.16)
                            scale: mon.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            readonly property string showing: (win.landing.indexOf(mon.nm) >= 0 && win.mapPreview) || Wall.descFor(mon.nm).path
                            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                source: monRect.showing ? (WallMore.thumbOf(monRect.showing) || "file://" + monRect.showing) : ""
                                sourceSize: Qt.size(320, 180) }
                            Rectangle { anchors { left: parent.left; bottom: parent.bottom; margins: Theme.px(4) }
                                width: ml.implicitWidth + Theme.px(8); height: ml.implicitHeight + Theme.px(2); radius: Theme.px(4); color: Qt.rgba(0, 0, 0, 0.6)
                                Text { id: ml; anchors.centerIn: parent; text: Desk.displayName(mon.nm); color: "white"; font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
                        }
                        // workspace badge: target just this monitor's current workspace
                        MouseArea {
                            id: wsb
                            anchors { right: parent.right; top: parent.top; margins: Theme.px(4) }
                            width: wl.implicitWidth + Theme.px(10); height: wl.implicitHeight + Theme.px(4)
                            visible: mon.ws > 0
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { win.wsMode = mon.ws; win.wsMon = mon.nm }
                            Rectangle { anchors.fill: parent; radius: Theme.px(4)
                                color: win.wsMode === mon.ws ? Theme.primary : Qt.rgba(0, 0, 0, wsb.containsMouse ? 0.8 : 0.6) }
                            Text { id: wl; anchors.centerIn: parent; text: "ws " + mon.ws + (Wall.wsHas(mon.ws) ? " ●" : "")
                                color: win.wsMode === mon.ws ? Theme.inkOnPrimary : "white"; font { family: Theme.fontMono; pixelSize: Theme.px(9) } }
                        }
                    }
                }
            }
        }

        // ---- body: rail + grid ----
        Item {
            id: body
            anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: info.top; margins: Theme.px(22); topMargin: Theme.px(14); bottomMargin: Theme.px(12) }

            Column {
                id: rail
                width: Theme.px(190)
                spacing: Theme.px(14)
                Rectangle {
                    width: parent.width; height: Theme.px(38); radius: Theme.px(11)
                    color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: win.query ? Theme.primary : Qt.rgba(1, 1, 1, 0.08)
                    Row {
                        anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(8)
                        Glyph { text: "\uf002"; size: Theme.px(11); color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: win.query || "type to search"; color: win.query ? Theme.pillText : Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(12) } anchors.verticalCenter: parent.verticalCenter }
                        Rectangle { visible: win.tab !== "wallhaven"; width: 1; height: Theme.px(14); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter
                            SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } } }
                    }
                }
                Column {
                    width: parent.width
                    spacing: Theme.px(2)
                    Chip { width: parent.width; label: "Library"; count: String(Wall.files.length); on: win.tab === "library"; onClicked: win.tab = "library" }
                    Chip { width: parent.width; label: "Wallhaven"; count: "web"; on: win.tab === "wallhaven"; onClicked: win.tab = "wallhaven" }
                    Chip { width: parent.width; label: "Favourites"; count: String(WallMore.favs.length); on: win.tab === "favs"; onClicked: win.tab = "favs" }
                    Chip { width: parent.width; label: "Recent"; count: String(WallMore.recent.length); on: win.tab === "recent"; onClicked: win.tab = "recent" }
                }
                Text { text: "COLOUR"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.5) } }
                Flow {
                    width: parent.width
                    spacing: Theme.px(9)
                    Repeater {
                        model: WallMore.buckets
                        delegate: MouseArea {
                            id: sw
                            required property string modelData
                            width: Theme.px(22); height: width
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { win.colorF = win.colorF === modelData ? "" : modelData; win.sel = 0 }
                            Rectangle { anchors.centerIn: parent; width: parent.width * (sw.containsMouse ? 1.15 : 1); height: width; radius: width / 2
                                color: WallMore.swatch[sw.modelData]; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2)
                                Behavior on width { NumberAnimation { duration: 120 } } }
                            Rectangle { anchors.centerIn: parent; visible: win.colorF === sw.modelData; width: parent.width + Theme.px(7); height: width; radius: width / 2
                                color: "transparent"; border.width: Theme.px(2); border.color: Theme.pillText }
                        }
                    }
                }
            }

            // ---- library / favourites / recent: pop-out cards ----
            GridView {
                id: grid
                visible: win.tab !== "wallhaven"
                anchors { left: rail.right; leftMargin: Theme.px(18); right: parent.right; top: parent.top; bottom: parent.bottom }
                readonly property int cols: Math.max(3, Math.floor(width / Theme.px(205)))
                cellWidth: width / cols
                cellHeight: (cellWidth - Theme.px(14)) * 9 / 16 + Theme.px(18)
                topMargin: Theme.px(46)            // room for the first row to pop out
                clip: true
                model: win.items
                currentIndex: win.sel
                highlightFollowsCurrentItem: false
                // keep the selected card in view, gliding rather than jumping
                onCurrentIndexChanged: {
                    const row = Math.floor(currentIndex / cols), top = row * cellHeight, bot = top + cellHeight
                    let y = contentY
                    if (top - topMargin < contentY) y = top - topMargin
                    else if (bot > contentY + height) y = bot - height
                    if (y !== contentY) { keyGlide.stop(); keyGlide.to = y; keyGlide.start() }
                }
                NumberAnimation { id: keyGlide; target: grid; property: "contentY"; duration: 160; easing.type: Easing.OutCubic }
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 4000; maximumFlickVelocity: 9000
                readonly property bool mouseOver: hoverProbe.hovered
                HoverHandler { id: hoverProbe }
                cacheBuffer: cellHeight * 3
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    width: grid.cellWidth; height: grid.cellHeight
                    readonly property bool isImg: modelData.kind === "image"
                    readonly property string fieldUrl: isImg ? WallMore.fieldOf(modelData.path) : ""
                    readonly property bool hot: hov.containsMouse || (index === win.sel && !grid.mouseOver)
                    readonly property bool inUse: Wall.outputs.some(o => {
                        const d = Wall.descFor(o.name)
                        return isImg ? d.path === modelData.path : (d.kind === "scene" && d.scene === modelData.scene)
                    })
                    // scene id for the live cards (delegate scope, so the gradient stops can see it)
                    readonly property string sc: modelData.scene ?? "space"
                    z: hot ? 10 : 0
                    MouseArea {
                        id: hov
                        anchors.fill: parent
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.apply(cell.modelData)
                    }
                    Item {
                        id: card
                        anchors { fill: parent; margins: Theme.px(7); bottomMargin: Theme.px(11) }
                        transform: Translate { y: cell.hot ? -Theme.px(4) : 0; Behavior on y { SpringAnimation { spring: 4; damping: 0.4 } } }
                        ClippingRectangle {
                            id: bg
                            anchors.fill: parent
                            radius: Theme.px(14)
                            color: cell.isImg ? WallMore.hexOf(cell.modelData.path) : Theme.card
                            border.width: cell.index === win.sel ? Theme.px(2) : 1
                            border.color: cell.index === win.sel ? Theme.primary : Qt.rgba(1, 1, 1, 0.08)
                            Image {
                                id: thumb
                                anchors.fill: parent
                                visible: cell.isImg
                                source: cell.isImg ? (WallMore.thumbOf(cell.modelData.path) || "file://" + cell.modelData.path) : ""
                                sourceSize: Qt.size(480, 270)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                scale: cell.hot && !cell.fieldUrl ? 1.06 : 1
                                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                            }
                            // characters: the card dims back so they stand out
                            Rectangle { anchors.fill: parent; color: "black"; opacity: cell.hot && cell.fieldUrl ? 0.5 : 0
                                Behavior on opacity { NumberAnimation { duration: 260 } } }
                            // the live scene cards
                            Rectangle {
                                anchors.fill: parent; visible: cell.modelData.kind === "scene"
                                gradient: Gradient {
                                    GradientStop { position: 0; color: sc === "aurora" ? Qt.darker(Scene.colA, 1.3) : sc === "horizon" ? Qt.darker(Scene.colC, 2.2) : sc === "cyber" ? "#080b18" : sc === "orbital" ? "#0d1226" : Scene.colA }
                                    GradientStop { position: 0.6; color: sc === "aurora" ? Qt.darker(Scene.colD, 2.0) : sc === "horizon" ? Qt.darker(Scene.colB, 2.0) : sc === "cyber" ? Qt.darker(Scene.colC, 1.8) : sc === "orbital" ? Qt.darker(Scene.colB, 1.7) : Qt.darker(Scene.colB, 2.2) }
                                    GradientStop { position: 1; color: sc === "cyber" ? Qt.darker(Scene.colD, 2.0) : sc === "orbital" ? Qt.darker(Scene.colD, 2.2) : Qt.darker(Scene.colC, 2.6) }
                                }
                                Text { anchors.centerIn: parent; text: "LIVE · " + sc.toUpperCase(); color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(11); letterSpacing: Theme.px(3) } }
                            }
                            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * 0.45
                                gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.6) } } }
                        }
                        // the character, climbing out of the card
                        ShaderEffect {
                            id: cut
                            anchors.fill: parent
                            visible: cell.fieldUrl !== "" && fieldImg.status === Image.Ready && thumb.status === Image.Ready && pop > 0.01
                            property var src: thumb
                            property var field: fieldImg
                            property vector4d rim: Qt.vector4d(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.9 * pop)
                            fragmentShader: Qt.resolvedUrl("../../shaders/cutout.v1.frag.qsb")
                            property real pop: cell.hot ? 1 : 0
                            Behavior on pop { SpringAnimation { spring: 3.6; damping: 0.32; epsilon: 0.002 } }
                            transform: [
                                Scale { origin.x: cut.width / 2; origin.y: cut.height; xScale: 1 + 0.22 * cut.pop; yScale: 1 + 0.22 * cut.pop },
                                Translate { y: -cut.height * 0.12 * cut.pop }
                            ]
                            Image { id: fieldImg; visible: false; source: cell.hot ? cell.fieldUrl : ""; sourceSize: Qt.size(480, 270); asynchronous: true }
                        }
                        Text { anchors { left: parent.left; bottom: parent.bottom; margins: Theme.px(9) }
                            width: parent.width * 0.7; elide: Text.ElideRight
                            text: cell.modelData.name ?? ""; color: "white"; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.6)
                            font { family: Theme.fontMono; pixelSize: Theme.px(10.5) } }
                        Rectangle { visible: cell.inUse; anchors { right: parent.right; bottom: parent.bottom; margins: Theme.px(8) }
                            width: iu.implicitWidth + Theme.px(8); height: iu.implicitHeight + Theme.px(2); radius: Theme.px(4); color: Theme.primary
                            Text { id: iu; anchors.centerIn: parent; text: "in use"; color: Theme.inkOnPrimary; font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
                        MouseArea {
                            id: heart
                            visible: cell.isImg
                            anchors { right: parent.right; top: parent.top; margins: Theme.px(6) }
                            width: Theme.px(22); height: width
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: WallMore.toggleFav(cell.modelData.path)
                            readonly property bool fav: WallMore.isFav(cell.modelData.path)
                            Text { anchors.centerIn: parent; text: "♥"; color: heart.fav ? "#ff6b8a" : Qt.rgba(1, 1, 1, heart.containsMouse ? 0.9 : 0.5)
                                scale: heart.containsMouse ? 1.25 : 1; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.5)
                                font.pixelSize: Theme.px(14)
                                Behavior on scale { NumberAnimation { duration: 120 } } }
                        }
                    }
                }
            }
            RowWheel { view: grid; visible: grid.visible }
            Text {
                anchors.centerIn: grid
                visible: win.tab !== "wallhaven" && win.items.length === 0
                text: win.tab === "favs" ? "no favourites yet  ·  ♥ a card or ctrl+f" : win.tab === "recent" ? "nothing yet" : "nothing matches"
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(13) }
            }

            // ---- Wallhaven ----
            Item {
                id: wh
                visible: win.tab === "wallhaven"
                anchors { left: rail.right; leftMargin: Theme.px(18); right: parent.right; top: parent.top; bottom: parent.bottom }
                Row {
                    id: whBar
                    spacing: Theme.px(6)
                    Rectangle {
                        width: Theme.px(300); height: Theme.px(34); radius: Theme.px(10)
                        color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: whSearch.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.08)
                        TextInput {
                            id: whSearch
                            anchors { fill: parent; leftMargin: Theme.px(12); rightMargin: Theme.px(12) }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.pillText; selectionColor: Theme.primary; clip: true
                            font { family: Theme.fontMono; pixelSize: Theme.px(12) }
                            text: Wallhaven.query
                            onAccepted: { Wallhaven.query = text.trim(); Wallhaven.search(true) }
                            Keys.onEscapePressed: win.close()
                            Keys.onTabPressed: win.tab = "favs"
                            Keys.onBacktabPressed: win.tab = "library"
                            Text { visible: !whSearch.text; anchors.verticalCenter: parent.verticalCenter
                                text: "search wallhaven, enter"; color: Theme.pillDim; font: whSearch.font }
                        }
                    }
                    Repeater {
                        model: [{ v: "toplist", t: "Top" }, { v: "hot", t: "Hot" }, { v: "date_added", t: "New" }, { v: "random", t: "Random" }]
                        delegate: Chip { required property var modelData; label: modelData.t; on: Wallhaven.sorting === modelData.v
                            onClicked: { Wallhaven.sorting = modelData.v; Wallhaven.search(true) } }
                    }
                    Chip { label: "Anime"; on: Wallhaven.category === "010"; onClicked: { Wallhaven.category = Wallhaven.category === "010" ? "110" : "010"; Wallhaven.search(true) } }
                    Chip { label: "4K+"; on: Wallhaven.uhd; onClicked: { Wallhaven.uhd = !Wallhaven.uhd; Wallhaven.search(true) } }
                    Chip { label: "Ultrawide"; on: Wallhaven.wide; onClicked: { Wallhaven.wide = !Wallhaven.wide; Wallhaven.search(true) } }
                }
                GridView {
                    id: whGrid
                    anchors { left: parent.left; right: parent.right; top: whBar.bottom; bottom: parent.bottom; topMargin: Theme.px(12) }
                    clip: true
                    readonly property int cols: Math.max(3, Math.floor(width / Theme.px(205)))
                    cellWidth: width / cols
                    cellHeight: (cellWidth - Theme.px(14)) * 9 / 16 + Theme.px(14)
                    model: Wallhaven.items
                    boundsBehavior: Flickable.StopAtBounds
                    onAtYEndChanged: if (atYEnd && Wallhaven.items.length) Wallhaven.more()
                    delegate: MouseArea {
                        id: th
                        required property var modelData
                        readonly property bool busy: !!Wallhaven.downloading[modelData.id]
                        width: whGrid.cellWidth; height: whGrid.cellHeight
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { win.wantId = modelData.id; Wallhaven.download(modelData) }
                        ClippingRectangle {
                            anchors { fill: parent; margins: Theme.px(7) }
                            radius: Theme.px(14)
                            color: th.modelData.colors[0] ?? Theme.card
                            border.width: th.containsMouse ? Theme.px(2) : 1; border.color: th.containsMouse ? Theme.primary : Qt.rgba(1, 1, 1, 0.08)
                            scale: th.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            Image { anchors.fill: parent; source: th.modelData.thumb; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Rectangle {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: Theme.px(26)
                                gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.7) } }
                                Row {
                                    anchors { left: parent.left; leftMargin: Theme.px(9); verticalCenter: parent.verticalCenter }
                                    spacing: Theme.px(3)
                                    Repeater { model: th.modelData.colors.slice(0, 5)
                                        delegate: Rectangle { required property var modelData; width: Theme.px(8); height: width; radius: width / 2; color: modelData; anchors.verticalCenter: parent.verticalCenter } }
                                }
                                Text { anchors { right: parent.right; rightMargin: Theme.px(9); verticalCenter: parent.verticalCenter }
                                    text: th.modelData.res; color: "white"; font { family: Theme.fontMono; pixelSize: Theme.px(9) } }
                            }
                            Rectangle {
                                anchors.fill: parent; visible: th.busy; color: Qt.rgba(0, 0, 0, 0.55)
                                Text { anchors.centerIn: parent; text: "downloading…"; color: "white"; font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold } }
                            }
                        }
                    }
                }
                RowWheel { view: whGrid }
                Text {
                    anchors.centerIn: whGrid
                    visible: Wallhaven.error !== "" || (Wallhaven.loading && !Wallhaven.items.length)
                    text: Wallhaven.error || "loading…"
                    color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                }
            }
        }

        // ---- info strip ----
        Rectangle {
            id: info
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.px(22); bottomMargin: Theme.px(18) }
            height: Theme.px(42); radius: Theme.px(12)
            color: Qt.rgba(1, 1, 1, 0.045); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.06)
            readonly property var c: win.tab === "wallhaven" ? null : win.cur
            readonly property bool img: c?.kind === "image"
            readonly property var where: !img ? [] : Wall.outputs.filter(o => Wall.descFor(o.name).path === c.path).map(o => Desk.displayName(o.name))
                .concat(Object.keys(Wall.wsWalls).filter(k => Wall.wsWalls[k] === c.path).map(k => "ws " + k))
            Row {
                anchors { left: parent.left; leftMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
                spacing: Theme.px(14)
                Text { text: info.c?.name ?? (win.tab === "wallhaven" ? "Wallhaven" : ""); color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } anchors.verticalCenter: parent.verticalCenter }
                Text { visible: info.img; text: info.img ? WallMore.resOf(info.c.path) : ""; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } anchors.verticalCenter: parent.verticalCenter }
                Rectangle { visible: info.img; width: Theme.px(14); height: width; radius: Theme.px(4); anchors.verticalCenter: parent.verticalCenter
                    color: info.img ? WallMore.hexOf(info.c.path) : "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2) }
                Rectangle {
                    visible: info.img
                    anchors.verticalCenter: parent.verticalCenter
                    width: tg.implicitWidth + Theme.px(14); height: tg.implicitHeight + Theme.px(4); radius: height / 2
                    color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.secondary.r, Theme.secondary.g, Theme.secondary.b, 0.4)
                    Text { id: tg; anchors.centerIn: parent; text: info.img && WallMore.fieldOf(info.c.path) ? "✦ outline" : "scenery · fade"
                        color: Theme.secondary; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                }
                Text { visible: info.where.length > 0; text: "on " + info.where.join(" · "); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } anchors.verticalCenter: parent.verticalCenter }
            }
            Text {
                anchors { right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
                text: "arrows move   enter keep   ctrl+f ♥   tab source   esc back"
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) }
            }
        }
    }

    IpcHandler {
        target: "picker"
        function sel(n: int): void { win.sel = n }
        function tab(t: string): void { win.tab = t }
        function find(q: string): void { win.query = q }
        function state(): string { return JSON.stringify({ tab: win.tab, sel: win.sel, cur: win.cur?.name ?? "", targets: win.targets, ws: win.wsMode, n: win.items.length }) }
    }

    // a Wallhaven download goes straight on, to where the map points
    property string wantId: ""
    Connections {
        target: Wallhaven
        function onDownloaded(id, path) { if (win.wantId === id) { win.wantId = ""; win.apply({ kind: "image", path: path, name: win.nameOf(path) }) } }
    }
}
