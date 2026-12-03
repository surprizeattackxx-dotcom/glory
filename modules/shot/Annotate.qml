import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services

// Native screenshot annotator overlay (pen, arrow, box, redact, undo, copy/save).
PanelWindow {
    id: win
    screen: Hyprland.focusedMonitor ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) ?? Quickshell.screens[0] : Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    color: Qt.rgba(0, 0, 0, 0.78)
    WlrLayershell.namespace: "glory-annotate"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property string tool: "pen"         // pen | arrow | box | redact
    property color ink: Theme.primary
    property var strokes: []            // committed shapes
    property var draft: null            // active drag shape
    property string pendingAction: ""   // copy | save

    readonly property var paletteColors: [Theme.primary, "#ff5555", "#50fa7b", "#8be9fd", "#ffffff", "#15162e"]

    function close() { Desk.annotatePath = "" }
    function undo() {
        if (!strokes.length) return
        const next = strokes.slice(0, -1)
        strokes = next
        canvas.requestPaint()
    }
    function clearAll() {
        strokes = []
        draft = null
        canvas.requestPaint()
    }
    function finish(action) {
        const out = "/tmp/glory-annotated-" + Date.now() + ".png"
        if (!canvas.save(out)) {
            Island.splash("\uf040", "Annotate failed", "could not render image", "error", -1, 2400)
            return
        }
        if (action === "copy") {
            Quickshell.execDetached(["sh", "-c", 'wl-copy < "$1"', "sh", out])
            Island.splash("\uf0ea", "Annotated screenshot", "copied to clipboard", "ok", -1, 2400)
        } else {
            const dest = Shots.saveDir + "/Annotated-" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") + ".png"
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && cp "$2" "$3" && wl-copy < "$3"', "sh", Shots.saveDir, out, dest])
            Shelf.add([dest])
            Island.splash("\uf0c7", "Saved & shelved", dest.replace(Quickshell.env("HOME"), "~"), "ok", -1, 2800)
        }
        close()
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.close()
        Keys.onPressed: e => {
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Z) { win.undo(); e.accepted = true }
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_S) { win.finish("save"); e.accepted = true }
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_C) { win.finish("copy"); e.accepted = true }
        }
    }

    MouseArea { anchors.fill: parent; onClicked: win.close() }

    // hidden source image to read natural aspect ratio and paint onto Canvas
    Image {
        id: srcImg
        visible: false
        source: Desk.annotatePath ? "file://" + Desk.annotatePath : ""
        asynchronous: false
        onStatusChanged: if (status === Image.Ready) canvas.requestPaint()
    }

    readonly property real maxW: Math.max(Theme.px(320), width - Theme.px(120))
    readonly property real maxH: Math.max(Theme.px(240), height - Theme.px(160))
    readonly property real imgW: srcImg.implicitWidth > 0 ? srcImg.implicitWidth : 1280
    readonly property real imgH: srcImg.implicitHeight > 0 ? srcImg.implicitHeight : 720
    readonly property real fitScale: Math.min(maxW / imgW, maxH / imgH, 1.0)
    readonly property real boxW: Math.round(imgW * fitScale)
    readonly property real boxH: Math.round(imgH * fitScale)

    // ---- canvas container ----
    Rectangle {
        id: frame
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -Theme.px(24)
        width: win.boxW
        height: win.boxH
        radius: Theme.px(10)
        color: "#0b0c14"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
        clip: true

        MouseArea { anchors.fill: parent } // keep clicks on canvas from closing

        Canvas {
            id: canvas
            anchors.fill: parent

            function drawArrow(ctx, x1, y1, x2, y2, lw) {
                const ang = Math.atan2(y2 - y1, x2 - x1)
                const head = Math.max(Theme.px(12), lw * 3.5)
                ctx.beginPath()
                ctx.moveTo(x1, y1)
                ctx.lineTo(x2, y2)
                ctx.stroke()
                ctx.beginPath()
                ctx.moveTo(x2, y2)
                ctx.lineTo(x2 - head * Math.cos(ang - Math.PI / 6), y2 - head * Math.sin(ang - Math.PI / 6))
                ctx.lineTo(x2 - head * Math.cos(ang + Math.PI / 6), y2 - head * Math.sin(ang + Math.PI / 6))
                ctx.closePath()
                ctx.fill()
            }

            function drawShape(ctx, s) {
                if (!s) return
                ctx.save()
                ctx.strokeStyle = s.color
                ctx.fillStyle = s.color
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.lineWidth = Theme.px(3.5)
                if (s.tool === "pen" && s.pts && s.pts.length > 0) {
                    ctx.beginPath()
                    ctx.moveTo(s.pts[0].x, s.pts[0].y)
                    for (let i = 1; i < s.pts.length; i++) ctx.lineTo(s.pts[i].x, s.pts[i].y)
                    ctx.stroke()
                } else if (s.tool === "box") {
                    ctx.strokeRect(s.x1, s.y1, s.x2 - s.x1, s.y2 - s.y1)
                } else if (s.tool === "redact") {
                    ctx.fillStyle = "#0e1018"
                    ctx.fillRect(s.x1, s.y1, s.x2 - s.x1, s.y2 - s.y1)
                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.22)
                    ctx.lineWidth = 1
                    ctx.strokeRect(s.x1, s.y1, s.x2 - s.x1, s.y2 - s.y1)
                } else if (s.tool === "arrow") {
                    drawArrow(ctx, s.x1, s.y1, s.x2, s.y2, ctx.lineWidth)
                }
                ctx.restore()
            }

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (srcImg.status === Image.Ready) ctx.drawImage(srcImg, 0, 0, width, height)
                for (const s of win.strokes) drawShape(ctx, s)
                if (win.draft) drawShape(ctx, win.draft)
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.CrosshairCursor
            onPressed: m => {
                if (win.tool === "pen") {
                    win.draft = { tool: "pen", color: String(win.ink), pts: [{ x: m.x, y: m.y }] }
                } else {
                    win.draft = { tool: win.tool, color: String(win.ink), x1: m.x, y1: m.y, x2: m.x, y2: m.y }
                }
                canvas.requestPaint()
            }
            onPositionChanged: m => {
                if (!win.draft) return
                if (win.draft.tool === "pen") {
                    win.draft.pts.push({ x: m.x, y: m.y })
                } else {
                    win.draft.x2 = m.x
                    win.draft.y2 = m.y
                }
                canvas.requestPaint()
            }
            onReleased: {
                if (!win.draft) return
                const list = win.strokes.slice()
                list.push(win.draft)
                win.strokes = list
                win.draft = null
                canvas.requestPaint()
            }
        }
    }

    // ---- bottom toolbar pill ----
    Rectangle {
        id: bar
        anchors { horizontalCenter: parent.horizontalCenter; top: frame.bottom; topMargin: Theme.px(16) }
        width: barRow.implicitWidth + Theme.px(24)
        height: Theme.px(44)
        radius: height / 2
        color: Theme.pitchOpen
        border.width: 1
        border.color: Theme.pillEdge

        component ToolBtn: MouseArea {
            id: tb
            property string glyph: ""
            property string label: ""
            property bool on: false
            property bool primary: false
            width: tr.implicitWidth + Theme.px(18)
            height: Theme.px(30)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Rectangle {
                anchors.fill: parent; radius: height / 2
                color: tb.primary ? Theme.primary
                     : tb.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.24)
                     : Qt.rgba(1, 1, 1, tb.containsMouse ? 0.14 : 0.06)
            }
            Row {
                id: tr
                anchors.centerIn: parent
                spacing: Theme.px(5)
                Glyph { visible: tb.glyph !== ""; text: tb.glyph; size: Theme.px(11)
                    color: tb.primary ? Theme.inkOnPrimary : (tb.on ? Theme.primary : Theme.pillText); anchors.verticalCenter: parent.verticalCenter }
                Text { visible: tb.label !== ""; text: tb.label
                    color: tb.primary ? Theme.inkOnPrimary : (tb.on ? Theme.primary : Theme.pillText); anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold } }
            }
        }

        Row {
            id: barRow
            anchors.centerIn: parent
            spacing: Theme.px(6)

            ToolBtn { glyph: "\uf303"; label: "Pen"; on: win.tool === "pen"; onClicked: win.tool = "pen" }
            ToolBtn { glyph: "\uf061"; label: "Arrow"; on: win.tool === "arrow"; onClicked: win.tool = "arrow" }
            ToolBtn { glyph: "\uf0c8"; label: "Box"; on: win.tool === "box"; onClicked: win.tool = "box" }
            ToolBtn { glyph: "\uf070"; label: "Redact"; on: win.tool === "redact"; onClicked: win.tool = "redact" }

            Rectangle { width: 1; height: Theme.px(20); color: Qt.rgba(1, 1, 1, 0.12); anchors.verticalCenter: parent.verticalCenter }

            Repeater {
                model: win.paletteColors
                delegate: MouseArea {
                    required property color modelData
                    width: Theme.px(20); height: width
                    anchors.verticalCenter: parent.verticalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.ink = modelData
                    Rectangle {
                        anchors.centerIn: parent
                        width: Theme.px(16); height: width; radius: width / 2
                        color: modelData
                        border.width: win.ink === modelData ? Theme.px(2) : 1
                        border.color: win.ink === modelData ? "white" : Qt.rgba(1, 1, 1, 0.25)
                    }
                }
            }

            Rectangle { width: 1; height: Theme.px(20); color: Qt.rgba(1, 1, 1, 0.12); anchors.verticalCenter: parent.verticalCenter }

            ToolBtn { glyph: "\uf0e2"; label: "Undo"; onClicked: win.undo() }
            ToolBtn { glyph: "\uf12d"; label: "Clear"; onClicked: win.clearAll() }
            ToolBtn { glyph: "\uf0ea"; label: "Copy"; onClicked: win.finish("copy") }
            ToolBtn { glyph: "\uf0c7"; label: "Save"; primary: true; onClicked: win.finish("save") }
            ToolBtn { glyph: "\uf00d"; onClicked: win.close() }
        }
    }
}
