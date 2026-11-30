import QtQuick
import QtQuick.Shapes
import qs.core
import qs.components
import qs.services

// Audio tuner, jazz-club edition: a front-end for EasyEffects.
//   a stage in plum-black with a brass art-deco frame and a sunburst fan; the spectrum glows amber like
//   valves and is mirrored on the polished floor below; the preset's EQ curve is a rose neon sign;
//   the ON AIR lamp is global bypass; presets are brass-edged plates; the effect chain runs along the bottom.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(800)
    implicitHeight: Theme.px(560)
    onActiveChanged: { Eq.viewing = active; if (active) forceActiveFocus() }
    Keys.onEscapePressed: done()
    Component.onCompleted: { toY = targetY(); fromY = toY.slice(); mix = 1; curveTick++ }

    // the palette is the room's, not the desktop's
    readonly property color brass: "#d8a84a"
    readonly property color amber: "#ffb54a"
    readonly property color glow: "#ffd98a"
    readonly property color rose: "#ff5f9a"
    readonly property color teal: "#46d6c8"
    readonly property color ink: "#0c0813"
    readonly property bool on: Eq.enabled
    property int hov: -1
    readonly property real range: 14

    function fx(f) { return plot.width * Math.log(f / 20) / Math.log(1000) }
    function gy(db) { return plot.height / 2 - db * (plot.height / 2) / range }
    function fmtF(f) { return f >= 1000 ? (f / 1000).toFixed(f % 1000 ? 2 : 0).replace(/0$/, "") + " kHz" : Math.round(f) + " Hz" }
    function fmtG(g) { return (g > 0 ? "+" : "") + g.toFixed(1) + " dB" }

    // the curve morphs from the old preset's shape to the new one (mix 0 -> 1, with a little overshoot)
    readonly property int npts: 180
    property var fromY: new Array(npts).fill(0)
    property var toY: new Array(npts).fill(0)
    property real mix: 1
    property real flash: 0                     // 1 -> 0 after a preset change
    property real sweepX: -1                   // 0..1 across the plot, -1 = idle
    function targetY() {
        const o = []
        for (let k = 0; k < npts; k++) o.push(gy(Eq.totalDb(20 * Math.pow(1000, k / (npts - 1)))))
        return o
    }
    function shownY(k) { return fromY[k] + (toY[k] - fromY[k]) * mix }
    Connections {
        target: Eq
        function onBandsChanged() {
            const first = root.toY.every(v => v === 0)
            root.fromY = first ? root.targetY() : root.fromY.map((v, k) => root.shownY(k))
            root.toY = root.targetY()
            if (first) { root.mix = 1; return }
            morph.restart(); flashA.restart(); sweepA.restart()
        }
    }
    NumberAnimation { id: morph; target: root; property: "mix"; from: 0; to: 1; duration: 650; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
    NumberAnimation { id: flashA; target: root; property: "flash"; from: 1; to: 0; duration: 1100; easing.type: Easing.OutCubic }
    NumberAnimation { id: sweepA; target: root; property: "sweepX"; from: 0; to: 1.08; duration: 700; easing.type: Easing.InOutQuad; onFinished: root.sweepX = -1 }
    onMixChanged: curveTick++
    property int curveTick: 0
    readonly property var curve: {
        curveTick
        const out = []
        for (let k = 0; k < npts; k++) out.push(Qt.point(plot.width * k / (npts - 1), Math.max(-8, Math.min(plot.height + 8, shownY(k)))))
        return out
    }
    readonly property var fillPts: curve.concat([Qt.point(plot.width, gy(0)), Qt.point(0, gy(0))])

    // ---------------------------------------------------------------- header
    Item {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(22); topMargin: Theme.px(16) }
        height: Theme.px(38)
        Row {
            spacing: Theme.px(12); anchors.verticalCenter: parent.verticalCenter
            // a small deco fan
            Item { width: Theme.px(30); height: Theme.px(24); anchors.verticalCenter: parent.verticalCenter
                Repeater { model: 7
                    delegate: Rectangle { required property int index
                        width: Theme.px(1.6); height: Theme.px(22); x: parent.width / 2 - width / 2; y: parent.height - height; radius: 1
                        transformOrigin: Item.Bottom; rotation: -66 + index * 22; color: root.brass; opacity: index === 3 ? 1 : 0.7 } }
                Rectangle { width: Theme.px(9); height: width; radius: width / 2; color: root.ink; border.width: Theme.px(1.5); border.color: root.brass; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -Theme.px(3) } }
            }
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: Theme.px(1)
                Text { text: "T U N E R"; color: root.glow; font { family: Theme.fontMono; pixelSize: Theme.px(17); weight: Font.Bold } }
                Text { text: Eq.running ? ("NOW SPINNING  ·  " + (Eq.current || "—")) : "EASYEFFECTS IS NOT RUNNING"; color: root.brass; elide: Text.ElideRight; width: Theme.px(420)
                    font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(2) } }
            }
        }
        // the ON AIR lamp = global bypass
        MouseArea {
            id: air
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: Theme.px(132); height: Theme.px(34)
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            enabled: Eq.running
            onClicked: Eq.toggleBypass()
            Rectangle { id: lamp; anchors.fill: parent; radius: Theme.px(8)
                color: root.on ? Qt.rgba(1, 0.42, 0.1, air.containsMouse ? 0.34 : 0.24) : Qt.rgba(1, 1, 1, air.containsMouse ? 0.08 : 0.04)
                border.width: Theme.px(1.5); border.color: root.on ? root.amber : Qt.rgba(root.brass.r, root.brass.g, root.brass.b, 0.45)
                Behavior on color { ColorAnimation { duration: 160 } }
                // glass of the lamp: a highlight along the top
                Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(3) } height: parent.height * 0.4; radius: Theme.px(5)
                    gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, root.on ? 0.2 : 0.06) } GradientStop { position: 1; color: "transparent" } } } }
            Text { anchors.centerIn: parent; text: !Eq.running ? "OFFLINE" : root.on ? "ON AIR" : "BYPASS"; color: root.on ? root.glow : root.brass
                font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold; letterSpacing: Theme.px(3) }
                SequentialAnimation on opacity { running: root.on; loops: Animation.Infinite
                    PauseAnimation { duration: 4200 } NumberAnimation { to: 0.6; duration: 70 } NumberAnimation { to: 1; duration: 90 } NumberAnimation { to: 0.8; duration: 60 } NumberAnimation { to: 1; duration: 120 } } }
        }
    }

    // ---------------------------------------------------------------- the stage
    Rectangle {
        id: stage
        anchors { left: parent.left; right: parent.right; top: head.bottom; margins: Theme.px(22); topMargin: Theme.px(14) }
        height: Theme.px(332)
        radius: Theme.px(6)
        clip: true
        gradient: Gradient { GradientStop { position: 0; color: "#1a0f22" } GradientStop { position: 0.7; color: "#0d0814" } GradientStop { position: 1; color: "#08050c" } }

        // the sunburst: rays fanning up from the middle of the floor
        Item {
            x: stage.width / 2; y: stage.height - Theme.px(66)
            Repeater { model: 25
                delegate: Rectangle { required property int index
                    width: Theme.px(index % 2 ? 1 : 2.4); height: stage.height * 1.05; x: -width / 2; y: -height; transformOrigin: Item.Bottom
                    rotation: -72 + index * 6; color: root.brass; opacity: index % 2 ? 0.035 : 0.06 } }
        }
        // brass double frame and deco corners
        Rectangle { anchors.fill: parent; radius: stage.radius; color: "transparent"; border.width: Theme.px(1.4 + 2 * root.flash); border.color: Qt.lighter(Qt.rgba(root.brass.r, root.brass.g, root.brass.b, 0.75 + 0.25 * root.flash), 1 + root.flash * 0.6) }
        Rectangle { anchors { fill: parent; margins: Theme.px(5) } radius: Theme.px(3); color: "transparent"; border.width: 1; border.color: Qt.rgba(root.brass.r, root.brass.g, root.brass.b, 0.28) }
        Repeater { model: [[0, 0], [1, 0], [0, 1], [1, 1]]
            delegate: Item { required property var modelData
                x: modelData[0] ? stage.width - Theme.px(26) : 0; y: modelData[1] ? stage.height - Theme.px(26) : 0; width: Theme.px(26); height: Theme.px(26)
                // stepped corner
                Rectangle { width: Theme.px(16); height: Theme.px(2.5); color: root.brass; x: modelData[0] ? parent.width - width - Theme.px(3) : Theme.px(3); y: modelData[1] ? parent.height - height - Theme.px(3) : Theme.px(3) }
                Rectangle { width: Theme.px(2.5); height: Theme.px(16); color: root.brass; x: modelData[0] ? parent.width - width - Theme.px(3) : Theme.px(3); y: modelData[1] ? parent.height - height - Theme.px(3) : Theme.px(3) }
                Rectangle { width: Theme.px(6); height: width; rotation: 45; color: root.glow; x: modelData[0] ? parent.width - width - Theme.px(10) : Theme.px(10); y: modelData[1] ? parent.height - height - Theme.px(10) : Theme.px(10) } }
        }
        Text { x: Theme.px(36); y: Theme.px(10); text: "SPECTRUM"; color: root.brass; opacity: 0.8; font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(2.4) } }
        Text { anchors { right: parent.right; rightMargin: Theme.px(36) } y: Theme.px(10); text: "20 HZ  ·  20 KHZ"; color: root.brass; opacity: 0.8; font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(2.4) } }

        Item {
            id: plot
            anchors { fill: parent; leftMargin: Theme.px(44); rightMargin: Theme.px(26); topMargin: Theme.px(34); bottomMargin: Theme.px(88) }

            // grid: brass hairlines
            Repeater { model: [-12, -6, 0, 6, 12]
                delegate: Item { required property int modelData
                    y: root.gy(modelData); width: plot.width
                    Rectangle { width: parent.width; height: 1; color: Qt.rgba(root.brass.r, root.brass.g, root.brass.b, modelData === 0 ? 0.5 : 0.13) }
                    Text { x: -Theme.px(36); anchors.verticalCenter: parent.verticalCenter; text: (modelData > 0 ? "+" : "") + modelData; color: root.brass; opacity: modelData === 0 ? 1 : 0.7
                        font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
            }
            Repeater { model: [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000]
                delegate: Item { required property int modelData
                    x: root.fx(modelData); height: plot.height
                    Rectangle { width: 1; height: parent.height; color: Qt.rgba(root.brass.r, root.brass.g, root.brass.b, [100, 1000, 10000].indexOf(modelData) >= 0 ? 0.2 : 0.07) }
                    Text { y: plot.height + Theme.px(50); x: -width / 2; text: modelData >= 1000 ? modelData / 1000 + "k" : modelData; color: root.brass; opacity: 0.75
                        font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
            }

            // spectrum: amber valve glow, bottom up
            Repeater { model: Eq.bars
                delegate: Rectangle {
                    required property int index
                    readonly property real v: Eq.spec[index] ?? 0
                    width: Math.max(1, plot.width / Eq.bars - Theme.px(2)); x: index * plot.width / Eq.bars + Theme.px(1)
                    height: Math.max(Theme.px(2), v * plot.height * 0.95); anchors.bottom: plot.bottom
                    radius: width / 2; opacity: root.on ? 1 : 0.55
                    gradient: Gradient { GradientStop { position: 0; color: root.glow } GradientStop { position: 0.35; color: root.amber } GradientStop { position: 1; color: "#9a3b12" } }
                    // the bright cap
                    Rectangle { width: parent.width; height: Theme.px(2); radius: 1; color: "white"; opacity: 0.85 }
                }
            }
            // the same bars, upside-down on the polished floor, fading out
            Item {
                anchors { left: plot.left; right: plot.right; top: plot.bottom; topMargin: Theme.px(2) } height: Theme.px(50); clip: true
                Repeater { model: Eq.bars
                    delegate: Rectangle {
                        required property int index
                        readonly property real v: Eq.spec[index] ?? 0
                        width: Math.max(1, plot.width / Eq.bars - Theme.px(2)); x: index * plot.width / Eq.bars + Theme.px(1)
                        height: Math.max(Theme.px(2), v * plot.height * 0.95); y: 0; radius: width / 2; opacity: 0.32
                        gradient: Gradient { GradientStop { position: 0; color: root.amber } GradientStop { position: 0.4; color: Qt.rgba(1, 0.5, 0.2, 0.25) } GradientStop { position: 1; color: "transparent" } }
                    }
                }
                Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#0a060e" } } }
            }

            // the neon sign: fill, then tube glow
            Shape {
                id: sign
                anchors.fill: parent; opacity: root.on ? 1 : 0.4
                Behavior on opacity { NumberAnimation { duration: 240 } }
                ShapePath { strokeColor: "transparent"; fillColor: Qt.rgba(root.rose.r, root.rose.g, root.rose.b, 0.08); PathPolyline { path: root.fillPts } }
                ShapePath { strokeColor: Qt.rgba(1, 0.85, 0.5, 0.5 * root.flash); strokeWidth: Theme.px(26); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: root.curve } }
                ShapePath { strokeColor: Qt.rgba(root.rose.r, root.rose.g, root.rose.b, 0.10); strokeWidth: Theme.px(14); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: root.curve } }
                ShapePath { strokeColor: Qt.rgba(root.rose.r, root.rose.g, root.rose.b, 0.28); strokeWidth: Theme.px(6); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: root.curve } }
                ShapePath { strokeColor: "#ffd0e0"; strokeWidth: Theme.px(2); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: root.curve } }
                // a neon sign flickers now and then
                SequentialAnimation on opacity { running: root.on && Motion.scale > 0; loops: Animation.Infinite
                    PauseAnimation { duration: 6500 } NumberAnimation { to: 0.7; duration: 60 } NumberAnimation { to: 1; duration: 70 } NumberAnimation { to: 0.82; duration: 50 } NumberAnimation { to: 1; duration: 110 } }
            }

            // a beam of light that runs across when the preset changes
            Rectangle {
                visible: root.sweepX >= 0
                x: plot.width * root.sweepX - width / 2; y: -Theme.px(10); width: Theme.px(46); height: plot.height + Theme.px(20)
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 0.85, 0.5, 0.38) }
                    GradientStop { position: 1; color: "transparent" } }
            }
            // the preset's bands, as brass studs on the sign
            Repeater { model: Eq.bands
                delegate: Item { required property var modelData; required property int index
                    readonly property bool lit: root.hov === index
                    x: root.fx(Math.max(20, Math.min(20000, modelData.f)))
                    y: root.gy(modelData.g)
                    scale: 1 + root.flash * 0.9
                    Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }
                    Rectangle { anchors.centerIn: parent; width: Theme.px(lit ? 22 : 14); height: width; radius: width / 2; color: root.rose; opacity: lit ? 0.3 : 0.12; Behavior on width { NumberAnimation { duration: 120 } } }
                    Rectangle { anchors.centerIn: parent; width: Theme.px(7); height: width; radius: width / 2; color: root.ink; border.width: Theme.px(1.6); border.color: lit ? root.glow : root.brass }
                    MouseArea { anchors.centerIn: parent; width: Theme.px(26); height: Theme.px(26); hoverEnabled: true
                        onEntered: root.hov = index; onExited: if (root.hov === index) root.hov = -1 }
                    Item { visible: lit; y: -Theme.px(34); x: -rd.width / 2; width: rd.width; height: Theme.px(16)
                        Rectangle { anchors.fill: parent; anchors.margins: -Theme.px(5); radius: Theme.px(4); color: "#0c0813"; border.width: 1; border.color: root.brass }
                        Text { id: rd; anchors.centerIn: parent; text: root.fmtF(modelData.f) + "   " + root.fmtG(modelData.g) + "   Q " + modelData.q.toFixed(1); color: root.glow
                            font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: Font.Bold } } }
                }
            }

            Text { anchors.centerIn: parent; visible: Eq.bands.length === 0
                text: !Eq.running ? "start EasyEffects to hear the room" : "this preset has no equalizer bands"; color: root.brass; opacity: 0.8
                font { family: Theme.fontMono; pixelSize: Theme.px(11); letterSpacing: Theme.px(2); italic: true } }
        }
    }

    // ---------------------------------------------------------------- the set list
    Item {
        id: bottom
        anchors { left: parent.left; right: parent.right; top: stage.bottom; bottom: parent.bottom; margins: Theme.px(22); topMargin: Theme.px(14); bottomMargin: Theme.px(16) }
        Text { id: sl; text: "S E T   L I S T"; color: root.brass; font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(2.4) } }
        Flow {
            anchors { left: parent.left; right: parent.right; top: sl.bottom; topMargin: Theme.px(7) }
            spacing: Theme.px(7)
            Repeater { model: Eq.presets
                delegate: MouseArea {
                    id: pl
                    required property string modelData
                    readonly property bool cur: Eq.current === modelData
                    width: Math.min(Theme.px(250), pt.implicitWidth + Theme.px(28)); height: Theme.px(28)
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Eq.load(modelData)
                    Rectangle { anchors.fill: parent; radius: Theme.px(4)
                        color: pl.cur ? Qt.rgba(1, 0.7, 0.29, 0.18) : Qt.rgba(1, 1, 1, pl.containsMouse ? 0.08 : 0.03)
                        border.width: 1; border.color: pl.cur ? root.amber : Qt.rgba(root.brass.r, root.brass.g, root.brass.b, pl.containsMouse ? 0.7 : 0.38)
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle { anchors { fill: parent; margins: 2 } radius: Theme.px(2); color: "transparent"; border.width: 1; border.color: Qt.rgba(root.brass.r, root.brass.g, root.brass.b, pl.cur ? 0.5 : 0.14) } }
                    Rectangle { visible: pl.cur; width: Theme.px(5); height: width; rotation: 45; color: root.glow; anchors { left: parent.left; leftMargin: Theme.px(8); verticalCenter: parent.verticalCenter } }
                    Text { id: pt; anchors { left: parent.left; leftMargin: pl.cur ? Theme.px(20) : Theme.px(14); right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                        text: pl.modelData.toUpperCase(); elide: Text.ElideRight; color: pl.cur ? root.glow : Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: Font.Bold; letterSpacing: Theme.px(1.2) } }
                }
            }
        }
        // the signal chain and the door to the full editor
        Row {
            anchors { left: parent.left; bottom: parent.bottom }
            spacing: Theme.px(8)
            Text { text: "CHAIN"; color: root.brass; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(8.5); letterSpacing: Theme.px(2.4) } }
            Repeater { model: Eq.chain
                delegate: Row { required property string modelData; required property int index; spacing: Theme.px(8); anchors.verticalCenter: parent.verticalCenter
                    Text { visible: index > 0; text: "›"; color: root.brass; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                    Text { text: modelData; color: root.teal; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Bold; letterSpacing: Theme.px(1.2) } } }
            }
            Text { visible: Eq.chain.length > 0 && Eq.inGain !== 0; text: "  ·  IN " + root.fmtG(Eq.inGain); color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(9) } }
        }
        MouseArea {
            anchors { right: parent.right; bottom: parent.bottom }
            width: oe.implicitWidth + Theme.px(24); height: Theme.px(26)
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: Eq.openApp()
            Rectangle { anchors.fill: parent; radius: Theme.px(4); color: "transparent"; border.width: 1; border.color: Qt.rgba(root.brass.r, root.brass.g, root.brass.b, parent.containsMouse ? 0.9 : 0.5) }
            Text { id: oe; anchors.centerIn: parent; text: "OPEN EASYEFFECTS  ↗"; color: parent.containsMouse ? root.glow : root.brass; font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Bold; letterSpacing: Theme.px(1.4) } }
        }
    }
}
