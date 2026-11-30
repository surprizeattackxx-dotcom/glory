import QtQuick
import QtQuick.Shapes
import qs.core
import qs.components
import qs.services

// Audio tuner: a 10-band parametric equalizer as a HUD.
//   - the spectrum of what is actually playing (after the EQ while it is engaged) rises from the floor
//   - the response curve glows over it; ten diamond nodes sit on their bands: drag = gain,
//     wheel = gain, ctrl+wheel = Q, double-click = reset the band
//   - ENGAGE puts it on the whole system's output; presets below
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(800)
    implicitHeight: Theme.px(462)
    onActiveChanged: { Eq.viewing = active; if (active) forceActiveFocus() }
    Keys.onEscapePressed: done()

    readonly property color neon: Theme.primary
    readonly property color hot: Qt.lighter(Theme.primary, 1.7)
    readonly property bool on: Eq.enabled
    property int hov: -1                       // band under the pointer
    property int drag: -1                      // band being dragged
    readonly property int shown: drag >= 0 ? drag : hov
    readonly property real range: 14           // dB shown above and below the middle line

    function fx(f) { return plot.width * Math.log(f / 20) / Math.log(1000) }
    function gy(db) { return plot.height / 2 - db * (plot.height / 2) / range }
    function fmtF(f) { return f >= 1000 ? (f / 1000).toFixed(f % 1000 ? 1 : 0) + " kHz" : f + " Hz" }
    function fmtG(g) { return (g > 0 ? "+" : "") + g.toFixed(1) + " dB" }
    function nearest(x) {
        let b = 0, d = 1e9
        for (let i = 0; i < 10; i++) { const k = Math.abs(fx(Eq.freqs[i]) - x); if (k < d) { d = k; b = i } }
        return b
    }
    // the response curve, 160 points
    readonly property var curve: {
        const out = [], n = 160
        for (let k = 0; k < n; k++) out.push(Qt.point(plot.width * k / (n - 1), Math.max(-6, Math.min(plot.height + 6, gy(Eq.totalDb(20 * Math.pow(1000, k / (n - 1))))))))
        return out
    }
    readonly property var fillPts: curve.concat([Qt.point(plot.width, gy(0)), Qt.point(0, gy(0))])

    // ---------------------------------------------------------------- header
    Item {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(20); topMargin: Theme.px(16) }
        height: Theme.px(34)
        Row {
            spacing: Theme.px(10); anchors.verticalCenter: parent.verticalCenter
            Rectangle { width: Theme.px(3); height: Theme.px(26); radius: 2; color: root.neon; anchors.verticalCenter: parent.verticalCenter }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "TUNER"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(16); weight: Font.Bold; letterSpacing: Theme.px(5) } }
                Text { text: "10-BAND PARAMETRIC  //  " + (Eq.targetName ? Eq.physNode?.description ?? Eq.targetName : "SYSTEM OUTPUT"); color: Theme.pillDim; elide: Text.ElideRight; width: Theme.px(360)
                    font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(1.6) } }
            }
        }
        // engage switch
        MouseArea {
            id: eng
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: Theme.px(150); height: Theme.px(32)
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: Eq.toggle()
            Rectangle { anchors.fill: parent; radius: height / 2
                color: root.on ? Qt.rgba(root.neon.r, root.neon.g, root.neon.b, eng.containsMouse ? 0.30 : 0.2) : Qt.rgba(1, 1, 1, eng.containsMouse ? 0.10 : 0.05)
                border.width: 1; border.color: root.on ? Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.8) : Qt.rgba(1, 1, 1, 0.16)
                Behavior on color { ColorAnimation { duration: 140 } } }
            Row { anchors.centerIn: parent; spacing: Theme.px(9)
                Rectangle { id: led; width: Theme.px(8); height: width; radius: width / 2; color: root.on ? root.hot : Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity { running: root.on; loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } }
                    Rectangle { anchors.centerIn: parent; width: parent.width * 2.6; height: width; radius: width / 2; color: root.neon; opacity: root.on ? 0.22 : 0; z: -1 } }
                Text { text: root.on ? (Eq.active ? "ENGAGED" : "STARTING") : "BYPASS"; color: root.on ? root.hot : Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold; letterSpacing: Theme.px(2) } anchors.verticalCenter: parent.verticalCenter } }
        }
    }

    // ---------------------------------------------------------------- the graph
    Rectangle {
        id: frame
        anchors { left: parent.left; right: parent.right; top: head.bottom; margins: Theme.px(20); topMargin: Theme.px(14) }
        height: Theme.px(300)
        radius: Theme.px(14)
        color: Qt.rgba(0.01, 0.02, 0.035, 0.82)
        border.width: 1; border.color: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.28)
        clip: true

        // scanlines
        Canvas {
            anchors.fill: parent; opacity: 0.55
            onPaint: { const c = getContext("2d"); c.clearRect(0, 0, width, height); c.fillStyle = "rgba(255,255,255,0.035)"; for (let y = 0; y < height; y += 4) c.fillRect(0, y, width, 1) }
        }
        // a slow vertical sweep
        Rectangle {
            id: sweep
            width: Theme.px(70); height: parent.height; opacity: root.on ? 1 : 0.4
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.9; color: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.07) }
                GradientStop { position: 1; color: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.22) } }
            NumberAnimation on x { running: root.active && Motion.scale > 0; loops: Animation.Infinite; from: -Theme.px(70); to: frame.width; duration: 5200 }
        }

        // the plot
        Item {
            id: plot
            anchors { fill: parent; leftMargin: Theme.px(38); rightMargin: Theme.px(16); topMargin: Theme.px(26); bottomMargin: Theme.px(24) }

            // grid
            Repeater {
                model: [-12, -6, 0, 6, 12]
                delegate: Item { required property int modelData
                    y: root.gy(modelData); width: plot.width
                    Rectangle { width: parent.width; height: 1; color: modelData === 0 ? Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.45) : Qt.rgba(1, 1, 1, 0.07) }
                    Text { x: -Theme.px(34); anchors.verticalCenter: parent.verticalCenter; text: (modelData > 0 ? "+" : "") + modelData; color: modelData === 0 ? root.neon : Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
            }
            Repeater {
                model: [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000]
                delegate: Item { required property int modelData
                    x: root.fx(modelData); height: plot.height
                    Rectangle { width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, [100, 1000, 10000].indexOf(modelData) >= 0 ? 0.11 : 0.045) }
                    Text { y: plot.height + Theme.px(6); x: -width / 2; text: modelData >= 1000 ? modelData / 1000 + "k" : modelData; color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
            }

            // spectrum
            Repeater {
                model: Eq.bars
                delegate: Rectangle {
                    required property int index
                    readonly property real v: Eq.spec[index] ?? 0
                    width: Math.max(1, plot.width / Eq.bars - Theme.px(1.5)); x: index * plot.width / Eq.bars + Theme.px(0.5)
                    height: Math.max(Theme.px(1.5), v * plot.height * 0.92); anchors.bottom: plot.bottom
                    radius: width / 2
                    opacity: root.on ? 1 : 0.5
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(root.hot.r, root.hot.g, root.hot.b, 0.65) }
                        GradientStop { position: 1; color: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.05) } }
                }
            }

            // the curve: fill, then three strokes for the glow
            Shape {
                anchors.fill: parent; opacity: root.on ? 1 : 0.45
                Behavior on opacity { NumberAnimation { duration: 200 } }
                ShapePath { strokeColor: "transparent"; fillColor: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.10); PathPolyline { path: root.fillPts } }
                ShapePath { strokeColor: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.10); strokeWidth: Theme.px(11); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: root.curve } }
                ShapePath { strokeColor: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.26); strokeWidth: Theme.px(5); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: root.curve } }
                ShapePath { strokeColor: root.hot; strokeWidth: Theme.px(1.8); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: root.curve } }
            }

            // band nodes
            Repeater {
                model: 10
                delegate: Item {
                    id: nd
                    required property int index
                    readonly property bool lit: root.shown === index
                    x: root.fx(Eq.freqs[index]); y: root.gy(Eq.gains[index])
                    Behavior on y { enabled: root.drag < 0; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    // the guide down to the floor
                    Rectangle { x: -0.5; y: 0; width: 1; height: plot.height - nd.y; color: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, nd.lit ? 0.35 : 0.12) }
                    Rectangle { anchors.centerIn: parent; width: Theme.px(nd.lit ? 38 : 26); height: width; radius: width / 2; color: root.neon; opacity: nd.lit ? 0.22 : (root.on ? 0.1 : 0.04)
                        Behavior on width { NumberAnimation { duration: 140 } } }
                    Rectangle { anchors.centerIn: parent; width: Theme.px(nd.lit ? 15 : 11); height: width; rotation: 45; radius: Theme.px(2)
                        color: nd.lit ? root.hot : Qt.rgba(0.02, 0.03, 0.05, 1); border.width: Theme.px(1.6); border.color: root.on ? root.hot : Theme.pillDim
                        Behavior on width { NumberAnimation { duration: 120 } } }
                    // readout
                    Item { visible: nd.lit; y: -Theme.px(34); x: -rd.width / 2; width: rd.width; height: Theme.px(18)
                        Rectangle { anchors.fill: parent; anchors.margins: -Theme.px(4); radius: Theme.px(5); color: Qt.rgba(0.01, 0.02, 0.035, 0.92); border.width: 1; border.color: Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.5) }
                        Text { id: rd; anchors.centerIn: parent; text: root.fmtF(Eq.freqs[nd.index]) + "   " + root.fmtG(Eq.gains[nd.index]) + "   Q " + Eq.qv[nd.index].toFixed(1)
                            color: root.hot; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } } }
                }
            }

            MouseArea {
                anchors { fill: parent; margins: -Theme.px(14) }
                hoverEnabled: true
                preventStealing: true
                readonly property real ox: Theme.px(14)
                function gainAt(my) { return (plot.height / 2 - (my - ox)) * root.range / (plot.height / 2) }
                onPositionChanged: m => {
                    if (root.drag >= 0) Eq.setGain(root.drag, gainAt(m.y))
                    else root.hov = Math.abs(root.fx(Eq.freqs[root.nearest(m.x - ox)]) - (m.x - ox)) < plot.width * 0.055 ? root.nearest(m.x - ox) : -1
                }
                onPressed: m => { const b = root.nearest(m.x - ox); root.drag = b; root.hov = b; Eq.setGain(b, gainAt(m.y)) }
                onReleased: root.drag = -1
                onExited: if (root.drag < 0) root.hov = -1
                onDoubleClicked: m => Eq.setGain(root.nearest(m.x - ox), 0)
                onWheel: w => {
                    const b = root.hov >= 0 ? root.hov : root.nearest(w.x - ox), up = w.angleDelta.y > 0
                    if (w.modifiers & Qt.ControlModifier) Eq.setQ(b, Eq.qv[b] + (up ? 0.1 : -0.1))
                    else Eq.setGain(b, Eq.gains[b] + (up ? 0.5 : -0.5))
                    root.hov = b
                }
            }
        }

        // HUD corner brackets
        Repeater {
            model: [[0, 0], [1, 0], [0, 1], [1, 1]]
            delegate: Item { required property var modelData
                readonly property real s: Theme.px(14)
                x: modelData[0] ? frame.width - s - Theme.px(7) : Theme.px(7); y: modelData[1] ? frame.height - s - Theme.px(7) : Theme.px(7); width: s; height: s
                Rectangle { width: parent.width; height: 1.5; color: root.neon; opacity: 0.8; y: modelData[1] ? parent.height - 1.5 : 0 }
                Rectangle { width: 1.5; height: parent.height; color: root.neon; opacity: 0.8; x: modelData[0] ? parent.width - 1.5 : 0 } }
        }
        Text { x: Theme.px(14); y: Theme.px(8); text: "SPECTRUM " + (root.on ? "POST-EQ" : "LIVE"); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(1.6) } }
        Text { anchors { right: parent.right; rightMargin: Theme.px(16) } y: Theme.px(8); text: "20 HZ  —  20 KHZ   ±12 DB"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(1.6) } }
    }

    // ---------------------------------------------------------------- presets + headroom
    Item {
        anchors { left: parent.left; right: parent.right; top: frame.bottom; bottom: parent.bottom; margins: Theme.px(20); topMargin: Theme.px(14); bottomMargin: Theme.px(16) }
        Flow {
            id: chips
            width: parent.width - Theme.px(210); spacing: Theme.px(7)
            Repeater {
                model: Object.keys(Eq.presets)
                delegate: MouseArea {
                    id: pc
                    required property string modelData
                    width: pt.implicitWidth + Theme.px(24); height: Theme.px(28)
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Eq.usePreset(modelData)
                    readonly property bool cur: Eq.preset === modelData
                    Rectangle { anchors.fill: parent; radius: Theme.px(7); color: pc.cur ? Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.22) : Qt.rgba(1, 1, 1, pc.containsMouse ? 0.10 : 0.045)
                        border.width: 1; border.color: pc.cur ? Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.8) : Qt.rgba(1, 1, 1, 0.08)
                        Behavior on color { ColorAnimation { duration: 120 } } }
                    Text { id: pt; anchors.centerIn: parent; text: pc.modelData.toUpperCase(); color: pc.cur ? root.hot : Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1.2) } }
                }
            }
            Text { visible: Eq.preset === "Custom"; height: Theme.px(28); verticalAlignment: Text.AlignVCenter; text: "CUSTOM"; color: root.hot
                font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1.2) } }
        }
        // headroom
        Column {
            anchors { right: parent.right; top: parent.top }
            width: Theme.px(190); spacing: Theme.px(6)
            Row { width: parent.width
                Text { text: "HEADROOM"; color: Theme.pillDim; width: parent.width - hv.implicitWidth; font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.6) } }
                Text { id: hv; text: Eq.autoHeadroom ? Eq.preDb.toFixed(1) + " dB" : "OFF"; color: Eq.autoHeadroom && Eq.preDb < -0.05 ? root.hot : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } } }
            Row { spacing: Theme.px(6)
                MouseArea { width: ah.implicitWidth + Theme.px(18); height: Theme.px(24); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Eq.autoHeadroom = !Eq.autoHeadroom
                    Rectangle { anchors.fill: parent; radius: Theme.px(6); color: Eq.autoHeadroom ? Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.2) : Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: Eq.autoHeadroom ? Qt.rgba(root.neon.r, root.neon.g, root.neon.b, 0.6) : Qt.rgba(1, 1, 1, 0.08) }
                    Text { id: ah; anchors.centerIn: parent; text: "AUTO"; color: Eq.autoHeadroom ? root.hot : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: Font.Bold; letterSpacing: Theme.px(1.2) } } }
                MouseArea { width: rs.implicitWidth + Theme.px(18); height: Theme.px(24); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Eq.usePreset("Flat")
                    Rectangle { anchors.fill: parent; radius: Theme.px(6); color: Qt.rgba(1, 1, 1, parent.containsMouse ? 0.10 : 0.045); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08) }
                    Text { id: rs; anchors.centerIn: parent; text: "RESET"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: Font.Bold; letterSpacing: Theme.px(1.2) } } }
            }
            Text { width: parent.width; wrapMode: Text.WordWrap; text: "drag · wheel · ctrl+wheel = Q · double-click resets"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(8.5) } }
        }
    }
}
