import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.components
import qs.services

// Full Hyprland 0.56 (Hyprlua) display manager: visual monitor map, resolution, refresh rate,
// scale, position, rotation/flip, VRR, bit depth, color management/HDR, SDR tuning, mirror, and enable/disable.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(680)
    implicitHeight: Math.min(Theme.px(580), col.implicitHeight + Theme.px(36))
    Keys.onEscapePressed: done()

    property var monitors: []
    property string selectedName: ""
    property string note: ""

    readonly property var cur: {
        if (!monitors.length) return null
        const hit = monitors.find(m => m.name === selectedName)
        return hit ?? monitors.find(m => m.focused) ?? monitors[0]
    }

    onActiveChanged: if (active) { refresh(); forceActiveFocus() }

    function refresh() { if (!monP.running) monP.running = true }

    function applyLua(luaExpr) {
        if (actP.running) return
        root.note = "applying…"
        actP.command = ["hyprctl", "eval", luaExpr]
        actP.running = true
    }

    function curBitdepth(m) {
        return String(m?.currentFormat ?? "").includes("2101010") ? 10 : 8
    }

    function buildMonitorExpr(m, ov) {
        if (!m) return ""
        const o = ov ?? ({})
        if (o.disabled === true) return "hl.monitor({ output = '" + m.name + "', disabled = true })"
        const w = o.w ?? m.width
        const h = o.h ?? m.height
        const hz = o.hz ?? Math.round(Number(m.refreshRate ?? 60))
        const mode = o.mode ?? (w + "x" + h + "@" + hz)
        const pos = o.pos ?? (m.x + "x" + m.y)
        const scale = o.scale ?? Number(m.scale ?? 1.0)
        const transform = o.transform ?? Number(m.transform ?? 0)
        const bitdepth = o.bitdepth ?? curBitdepth(m)
        const cm = o.cm ?? String(m.colorManagementPreset || "srgb")
        const sdrB = o.sdrbrightness ?? Number(m.sdrBrightness ?? 1.0)
        const sdrS = o.sdrsaturation ?? Number(m.sdrSaturation ?? 1.0)
        const parts = [
            "output = '" + m.name + "'",
            "mode = '" + mode + "'",
            "position = '" + pos + "'",
            "scale = " + scale,
            "transform = " + transform,
            "bitdepth = " + bitdepth,
            "cm = '" + cm + "'",
            "sdrbrightness = " + sdrB.toFixed(2),
            "sdrsaturation = " + sdrS.toFixed(2),
            "disabled = false"
        ]
        if (o.vrr !== undefined) parts.push("vrr = " + o.vrr)
        const mir = o.mirror !== undefined ? o.mirror : (m.mirrorOf && m.mirrorOf !== "none" ? m.mirrorOf : "")
        if (mir) parts.push("mirror = '" + mir + "'")
        return "hl.monitor({ " + parts.join(", ") + " })"
    }

    function applyChange(m, ov) {
        const expr = buildMonitorExpr(m, ov)
        if (expr) applyLua(expr)
    }

    function applyLayout(posMap) {
        const active = monitors.filter(m => !m.disabled)
        if (!active.length) return
        const coords = active.map(m => {
            const p = posMap[m.name] ?? { x: m.x ?? 0, y: m.y ?? 0 }
            return { m: m, x: Math.round(p.x), y: Math.round(p.y) }
        })
        const minX = Math.min(...coords.map(c => c.x))
        const minY = Math.min(...coords.map(c => c.y))
        const exprs = coords.map(c => buildMonitorExpr(c.m, { pos: (c.x - minX) + "x" + (c.y - minY) }))
        applyLua(exprs.join("; "))
    }

    Process {
        id: monP
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text).filter(m => m.name !== "WAYLAND-1")
                    list.sort((a, b) => (a.x ?? 0) - (b.x ?? 0))
                    root.monitors = list
                    if (!root.selectedName && list.length) {
                        const f = list.find(m => m.focused) ?? list[0]
                        root.selectedName = f.name
                    }
                } catch (e) {}
            }
        }
    }
    Process {
        id: actP
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (t && t !== "ok") root.note = t
            }
        }
        onExited: {
            if (root.note === "applying…") root.note = ""
            refreshDelay.restart()
        }
    }
    Timer { id: refreshDelay; interval: 260; onTriggered: root.refresh() }

    component Chip: MouseArea {
        id: ch
        property string text: ""
        property bool on: false
        property bool danger: false
        implicitWidth: ct.implicitWidth + Theme.px(14); implicitHeight: Theme.px(23)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: ch.on ? Theme.primary
                 : ch.danger ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, ch.containsMouse ? 0.28 : 0.14)
                 : Qt.rgba(1, 1, 1, ch.containsMouse ? 0.16 : 0.08)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Text {
            id: ct; anchors.centerIn: parent; text: ch.text
            color: ch.on ? Theme.inkOnPrimary : ch.danger ? Theme.error : Theme.pillText
            font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: Font.Bold }
        }
    }

    component SecLabel: Text {
        color: Theme.pillDim
        width: Theme.px(92)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: Font.Bold }
    }

    Flickable {
        anchors { fill: parent; margins: Theme.px(18) }
        contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width
            spacing: Theme.px(10)

            // ---- Header ----
            Row {
                width: parent.width
                Text {
                    text: "DISPLAYS"
                    color: Theme.primary
                    anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold; letterSpacing: Theme.px(2) }
                }
                Item { width: parent.width - Theme.px(160); height: 1 }
                Chip { text: "Refresh"; onClicked: root.refresh() }
            }

            // ---- Visual Monitor Arrangement Map (drag to reposition, snaps to edges) ----
            Rectangle {
                id: mapBox
                width: parent.width
                height: Theme.px(156)
                radius: Theme.px(12)
                color: Theme.pitchCard
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.06)
                clip: true

                readonly property var activeMons: root.monitors.filter(m => !m.disabled)
                function logW(m) {
                    const tr = Number(m?.transform ?? 0) % 4
                    const raw = (tr === 1 || tr === 3) ? (m?.height ?? 1080) : (m?.width ?? 1920)
                    return raw / Math.max(0.5, Number(m?.scale ?? 1))
                }
                function logH(m) {
                    const tr = Number(m?.transform ?? 0) % 4
                    const raw = (tr === 1 || tr === 3) ? (m?.width ?? 1920) : (m?.height ?? 1080)
                    return raw / Math.max(0.5, Number(m?.scale ?? 1))
                }
                readonly property real minX: activeMons.length ? Math.min(...activeMons.map(m => m.x ?? 0)) : 0
                readonly property real minY: activeMons.length ? Math.min(...activeMons.map(m => m.y ?? 0)) : 0
                readonly property real maxX: activeMons.length ? Math.max(...activeMons.map(m => (m.x ?? 0) + logW(m))) : 1920
                readonly property real maxY: activeMons.length ? Math.max(...activeMons.map(m => (m.y ?? 0) + logH(m))) : 1080
                readonly property real spanW: Math.max(1, maxX - minX)
                readonly property real spanH: Math.max(1, maxY - minY)
                readonly property real k: Math.min((width - Theme.px(56)) / spanW, (height - Theme.px(44)) / spanH)
                readonly property real offX: (width - spanW * k) / 2
                readonly property real offY: (height - Theme.px(14) - spanH * k) / 2

                function snapPos(mon, rx, ry) {
                    const mw = logW(mon), mh = logH(mon)
                    const thresh = 220
                    let bestX = rx, bestDx = thresh
                    let bestY = ry, bestDy = thresh
                    for (const o of activeMons) {
                        if (o.name === mon.name) continue
                        const ox = o.x ?? 0, oy = o.y ?? 0, ow = logW(o), oh = logH(o)
                        const xCands = [ox, ox + ow, ox - mw, ox + ow - mw, ox + (ow - mw) / 2]
                        for (const c of xCands) {
                            const d = Math.abs(rx - c)
                            if (d < bestDx) { bestDx = d; bestX = c }
                        }
                        const yCands = [oy, oy + oh, oy - mh, oy + oh - mh, oy + (oh - mh) / 2]
                        for (const c of yCands) {
                            const d = Math.abs(ry - c)
                            if (d < bestDy) { bestDy = d; bestY = c }
                        }
                    }
                    return { x: Math.round(bestX), y: Math.round(bestY) }
                }

                Repeater {
                    model: mapBox.activeMons
                    delegate: MouseArea {
                        id: mb
                        required property var modelData
                        readonly property bool sel: root.cur && root.cur.name === modelData.name
                        property bool dragging: false
                        property real startMouseX: 0
                        property real startMouseY: 0
                        property real startMonX: 0
                        property real startMonY: 0
                        property real previewX: modelData.x ?? 0
                        property real previewY: modelData.y ?? 0

                        z: dragging ? 20 : sel ? 5 : 1
                        x: mapBox.offX + ((dragging ? previewX : (modelData.x ?? 0)) - mapBox.minX) * mapBox.k
                        y: mapBox.offY + ((dragging ? previewY : (modelData.y ?? 0)) - mapBox.minY) * mapBox.k
                        width: Math.max(Theme.px(48), mapBox.logW(modelData) * mapBox.k - Theme.px(3))
                        height: Math.max(Theme.px(30), mapBox.logH(modelData) * mapBox.k - Theme.px(3))
                        hoverEnabled: true
                        cursorShape: dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        onPressed: m => {
                            root.selectedName = modelData.name
                            const pt = mapToItem(mapBox, m.x, m.y)
                            startMouseX = pt.x
                            startMouseY = pt.y
                            startMonX = modelData.x ?? 0
                            startMonY = modelData.y ?? 0
                            previewX = startMonX
                            previewY = startMonY
                        }
                        onPositionChanged: m => {
                            if (!pressed) return
                            const pt = mapToItem(mapBox, m.x, m.y)
                            const dx = pt.x - startMouseX
                            const dy = pt.y - startMouseY
                            if (!dragging && (Math.abs(dx) > 4 || Math.abs(dy) > 4)) dragging = true
                            if (dragging) {
                                const rawX = startMonX + dx / Math.max(0.0001, mapBox.k)
                                const rawY = startMonY + dy / Math.max(0.0001, mapBox.k)
                                const sn = mapBox.snapPos(modelData, rawX, rawY)
                                previewX = sn.x
                                previewY = sn.y
                            }
                        }
                        onReleased: {
                            if (dragging) {
                                dragging = false
                                const posMap = {}
                                posMap[modelData.name] = { x: previewX, y: previewY }
                                root.applyLayout(posMap)
                            }
                        }
                        onCanceled: dragging = false

                        Rectangle {
                            anchors.fill: parent; radius: Theme.px(7)
                            color: mb.dragging ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.36)
                                 : mb.sel ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.24)
                                 : Qt.rgba(1, 1, 1, mb.containsMouse ? 0.12 : 0.06)
                            border.width: mb.sel || mb.dragging ? 1.5 : 1
                            border.color: mb.sel || mb.dragging ? Theme.primary : Qt.rgba(1, 1, 1, 0.14)
                        }
                        Column {
                            anchors.centerIn: parent
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: mb.modelData.name
                                color: mb.sel || mb.dragging ? Theme.primary : Theme.pillText
                                font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: mb.dragging ? (Math.round(mb.previewX) + ", " + Math.round(mb.previewY)) : (mb.modelData.width + "×" + mb.modelData.height)
                                color: mb.dragging ? Theme.pillText : Theme.pillDim
                                font { family: Theme.fontMono; pixelSize: Theme.px(8) }
                            }
                        }
                    }
                }

                Text {
                    anchors { bottom: parent.bottom; right: parent.right; margins: Theme.px(6) }
                    text: "drag to arrange · snaps to edges"
                    color: Theme.pillDim; opacity: 0.7
                    font { family: Theme.fontMono; pixelSize: Theme.px(8.5) }
                }
            }

            // ---- Monitor selector pills (includes disabled outputs) ----
            Flow {
                width: parent.width; spacing: Theme.px(6)
                Repeater {
                    model: root.monitors
                    delegate: Chip {
                        required property var modelData
                        text: modelData.name + (modelData.disabled ? " (off)" : "")
                        on: root.cur && root.cur.name === modelData.name
                        onClicked: root.selectedName = modelData.name
                    }
                }
            }

            // ---- Selected Monitor Inspector ----
            Rectangle {
                id: insp
                visible: root.cur !== null
                readonly property var m: root.cur
                readonly property bool off: !!(m && m.disabled)
                readonly property bool isTv: !!(m && Config.s.viewportScreen === m.name)
                readonly property real curScale: Number(m?.scale ?? 1.0)
                readonly property int curHz: Math.round(Number(m?.refreshRate ?? 60))
                readonly property int curTrans: Number(m?.transform ?? 0)
                readonly property int curRot: curTrans % 4
                readonly property bool curFlip: curTrans >= 4
                readonly property int curBit: root.curBitdepth(m)
                readonly property string curCm: String(m?.colorManagementPreset || "srgb")
                readonly property string curMir: (m?.mirrorOf && m.mirrorOf !== "none") ? m.mirrorOf : ""

                readonly property var availRes: {
                    if (!m) return []
                    const seen = {}
                    const out = []
                    for (const s of (m.availableModes ?? [])) {
                        const r = s.split("@")[0]
                        if (r && !seen[r]) { seen[r] = true; out.push(r) }
                    }
                    const curR = m.width + "x" + m.height
                    if (!seen[curR]) out.unshift(curR)
                    return out.slice(0, 6)
                }
                readonly property var availHz: {
                    if (!m) return [60]
                    const prefix = m.width + "x" + m.height + "@"
                    const set = {}
                    for (const s of (m.availableModes ?? [])) {
                        if (s.startsWith(prefix)) {
                            const hz = Math.round(parseFloat(s.slice(prefix.length)))
                            if (hz > 0) set[hz] = true
                        }
                    }
                    const arr = Object.keys(set).map(Number).sort((a, b) => a - b)
                    return arr.length ? arr.slice(-6) : [curHz]
                }

                width: parent.width
                height: inspCol.implicitHeight + Theme.px(24)
                radius: Theme.px(12)
                color: Theme.pitchCard
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.06)

                Column {
                    id: inspCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(12) }
                    spacing: Theme.px(9)

                    // Monitor title + TV/Disable actions
                    Row {
                        width: parent.width; spacing: Theme.px(8)
                        Column {
                            width: parent.width - Theme.px(155)
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: (insp.m?.name ?? "") + (insp.m?.description ? "  ·  " + insp.m.description : "")
                                color: Theme.pillText
                                font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold }
                            }
                            Text {
                                text: insp.off ? "disabled" : ((insp.m?.width ?? 0) + "×" + (insp.m?.height ?? 0) + " @ " + insp.curHz + "Hz · " + insp.curScale.toFixed(2) + "× · " + insp.curBit + "-bit · " + insp.curCm + " · pos " + (insp.m?.x ?? 0) + "," + (insp.m?.y ?? 0))
                                color: Theme.pillDim
                                font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                            }
                        }
                        Row {
                            spacing: Theme.px(6); anchors.verticalCenter: parent.verticalCenter
                            Chip {
                                text: insp.isTv ? "TV Role" : "Set TV"
                                on: insp.isTv
                                onClicked: if (insp.m) Config.s.viewportScreen = insp.isTv ? "" : insp.m.name
                            }
                            Chip {
                                text: insp.off ? "Enable" : "Disable"
                                danger: !insp.off
                                onClicked: {
                                    if (!insp.m) return
                                    if (insp.off) root.applyChange(insp.m, { mode: "preferred", pos: "auto", scale: 1, disabled: false })
                                    else if (root.monitors.filter(x => !x.disabled).length > 1) root.applyChange(insp.m, { disabled: true })
                                }
                            }
                        }
                    }

                    // Resolution
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Resolution" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: insp.availRes
                                delegate: Chip {
                                    required property string modelData
                                    text: modelData
                                    on: insp.m && (insp.m.width + "x" + insp.m.height) === modelData
                                    onClicked: {
                                        const parts = modelData.split("x")
                                        root.applyChange(insp.m, { w: parseInt(parts[0]), h: parseInt(parts[1]) })
                                    }
                                }
                            }
                        }
                    }

                    // Refresh Rate
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Refresh" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: insp.availHz
                                delegate: Chip {
                                    required property int modelData
                                    text: modelData + " Hz"
                                    on: Math.abs(insp.curHz - modelData) <= 1
                                    onClicked: root.applyChange(insp.m, { hz: modelData })
                                }
                            }
                        }
                    }

                    // Scale
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Scale" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: [1.0, 1.25, 1.5, 1.75, 2.0]
                                delegate: Chip {
                                    required property real modelData
                                    text: modelData + "×"
                                    on: Math.abs(insp.curScale - modelData) < 0.05
                                    onClicked: root.applyChange(insp.m, { scale: modelData })
                                }
                            }
                        }
                    }

                    // Rotation & Flip
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Transform" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: [{ v: 0, t: "0°" }, { v: 1, t: "90°" }, { v: 2, t: "180°" }, { v: 3, t: "270°" }]
                                delegate: Chip {
                                    required property var modelData
                                    text: modelData.t
                                    on: insp.curRot === modelData.v
                                    onClicked: root.applyChange(insp.m, { transform: modelData.v + (insp.curFlip ? 4 : 0) })
                                }
                            }
                            Chip {
                                text: "Flip"
                                on: insp.curFlip
                                onClicked: root.applyChange(insp.m, { transform: insp.curRot + (insp.curFlip ? 0 : 4) })
                            }
                        }
                    }

                    // Position
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Position" }
                        Row {
                            spacing: Theme.px(6)
                            Rectangle {
                                width: Theme.px(74); height: Theme.px(24); radius: Theme.px(7)
                                color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: posX.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.1)
                                TextInput {
                                    id: posX; anchors { fill: parent; margins: Theme.px(4) }
                                    text: String(insp.m?.x ?? 0); color: Theme.pillText; selectByMouse: true
                                    font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                                    onAccepted: root.applyChange(insp.m, { pos: (parseInt(posX.text) || 0) + "x" + (parseInt(posY.text) || 0) })
                                }
                            }
                            Text { text: "×"; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                            Rectangle {
                                width: Theme.px(74); height: Theme.px(24); radius: Theme.px(7)
                                color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: posY.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.1)
                                TextInput {
                                    id: posY; anchors { fill: parent; margins: Theme.px(4) }
                                    text: String(insp.m?.y ?? 0); color: Theme.pillText; selectByMouse: true
                                    font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                                    onAccepted: root.applyChange(insp.m, { pos: (parseInt(posX.text) || 0) + "x" + (parseInt(posY.text) || 0) })
                                }
                            }
                            Chip { text: "Set"; onClicked: root.applyChange(insp.m, { pos: (parseInt(posX.text) || 0) + "x" + (parseInt(posY.text) || 0) }) }
                            Chip { text: "Auto"; onClicked: root.applyChange(insp.m, { pos: "auto" }) }
                        }
                    }

                    // VRR & Bit Depth
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Sync / Depth" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: [{ v: 0, t: "VRR Off" }, { v: 1, t: "VRR On" }, { v: 2, t: "VRR Full" }]
                                delegate: Chip {
                                    required property var modelData
                                    text: modelData.t
                                    on: modelData.v === 0 ? !(insp.m?.vrr) : !!(insp.m?.vrr) && modelData.v === 1
                                    onClicked: root.applyChange(insp.m, { vrr: modelData.v })
                                }
                            }
                            Item { width: Theme.px(8); height: 1 }
                            Repeater {
                                model: [8, 10]
                                delegate: Chip {
                                    required property int modelData
                                    text: modelData + "-bit"
                                    on: insp.curBit === modelData
                                    onClicked: root.applyChange(insp.m, { bitdepth: modelData })
                                }
                            }
                        }
                    }

                    // Color Management / HDR
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Color / HDR" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: [{ v: "srgb", t: "sRGB" }, { v: "auto", t: "Auto" }, { v: "wide", t: "Wide" }, { v: "hdr", t: "HDR" }, { v: "hdredid", t: "HDR EDID" }]
                                delegate: Chip {
                                    required property var modelData
                                    text: modelData.t
                                    on: insp.curCm === modelData.v
                                    onClicked: root.applyChange(insp.m, { cm: modelData.v })
                                }
                            }
                        }
                    }

                    // SDR Brightness & Saturation (presets for HDR mode)
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "SDR Bright" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: [0.8, 1.0, 1.2, 1.4, 1.6]
                                delegate: Chip {
                                    required property real modelData
                                    text: modelData.toFixed(1) + "×"
                                    on: Math.abs(Number(insp.m?.sdrBrightness ?? 1.0) - modelData) < 0.05
                                    onClicked: root.applyChange(insp.m, { sdrbrightness: modelData })
                                }
                            }
                        }
                    }
                    Row {
                        visible: !insp.off; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "SDR Sat" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Repeater {
                                model: [0.8, 0.9, 1.0, 1.1, 1.25]
                                delegate: Chip {
                                    required property real modelData
                                    text: modelData.toFixed(2)
                                    on: Math.abs(Number(insp.m?.sdrSaturation ?? 1.0) - modelData) < 0.04
                                    onClicked: root.applyChange(insp.m, { sdrsaturation: modelData })
                                }
                            }
                        }
                    }

                    // Mirror
                    Row {
                        visible: !insp.off && root.monitors.length > 1; width: parent.width; spacing: Theme.px(6)
                        SecLabel { text: "Mirror" }
                        Flow {
                            width: parent.width - Theme.px(98); spacing: Theme.px(4)
                            Chip {
                                text: "None"
                                on: insp.curMir === ""
                                onClicked: root.applyChange(insp.m, { mirror: "" })
                            }
                            Repeater {
                                model: root.monitors.filter(x => x.name !== (insp.m?.name ?? "") && !x.disabled)
                                delegate: Chip {
                                    required property var modelData
                                    text: modelData.name
                                    on: insp.curMir === modelData.name
                                    onClicked: root.applyChange(insp.m, { mirror: modelData.name })
                                }
                            }
                        }
                    }
                }
            }

            Text { visible: root.note !== ""; text: root.note; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }
    }
}
