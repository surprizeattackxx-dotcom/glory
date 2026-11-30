import QtQuick
import QtQuick.Shapes
import qs.core
import qs.components
import qs.services

// Volume dial (after sudarshanmg/liquid-glass osd/KnobRing.qml, MIT): a glass disc in the
// middle of the screen with a springy 270° arc; past 100% a second accent arc runs over it.
Item {
    id: knob
    property real reveal: 0
    property var screen: null
    property real windowY: 0
    readonly property var d: Island.osd
    readonly property real level: d.value < 0 ? 0 : d.value
    readonly property bool muted: d.label === "Muted" || d.label === "Mic off"

    property real mainSweep: 270 * Math.min(1, level)
    property real boostSweep: 270 * Math.max(0, Math.min(1, level - 1))
    Behavior on mainSweep { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.2 } }
    Behavior on boostSweep { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.2 } }

    width: Theme.px(150); height: width
    opacity: reveal
    scale: 0.86 + 0.14 * reveal
    visible: reveal > 0.01

    // soft drop shadow
    Rectangle {
        anchors.centerIn: parent; anchors.verticalCenterOffset: Theme.px(8)
        width: parent.width * 0.96; height: width; radius: width / 2
        color: Qt.rgba(0, 0, 0, 0.35)
    }
    Rectangle {
        id: disc
        anchors.fill: parent
        radius: width / 2
        color: Qt.rgba(Theme.pitchBase.r, Theme.pitchBase.g, Theme.pitchBase.b, Theme.skin === "chill" || Theme.skin === "block" ? 0.92 : 0.55)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
        Refraction {
            target: disc; screen: knob.screen; source: "screen"
            radius: disc.radius; windowY: knob.windowY; follow: knob.scale
            strength: knob.reveal * (Theme.skin === "liquid" || Theme.skin === "glass" ? 1 : 0)
        }
        ChromeEdge { radius: disc.radius; screen: knob.screen; windowY: knob.windowY; restIntensity: 0.45; bandScale: 0.6 }
    }
    Shape {
        id: ring
        anchors.fill: parent
        anchors.margins: Theme.px(16)
        preferredRendererType: Shape.CurveRenderer
        readonly property real r: width / 2 - Theme.px(2)
        ShapePath {
            fillColor: "transparent"; strokeColor: Qt.rgba(1, 1, 1, 0.12); strokeWidth: Theme.px(4); capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.r; radiusY: ring.r; startAngle: 135; sweepAngle: 270 }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: knob.muted ? Qt.rgba(1, 1, 1, 0.3) : Theme.pillText
            strokeWidth: knob.mainSweep > 0.5 ? Theme.px(4) : 0; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.r; radiusY: ring.r; startAngle: 135; sweepAngle: knob.mainSweep }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: knob.muted ? "transparent" : Theme.primary
            strokeWidth: knob.boostSweep > 0.5 ? Theme.px(4) : 0; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.r; radiusY: ring.r; startAngle: 135; sweepAngle: knob.boostSweep }
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: Theme.px(2)
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: knob.d.glyph; size: Theme.px(15); color: knob.muted ? Theme.error : Theme.primary }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: knob.d.value >= 0 ? Math.round(knob.level * 100) : knob.d.label
            color: Theme.pillText
            font { family: Theme.fontMono; pixelSize: Theme.px(knob.d.value >= 0 ? 26 : 13); weight: Font.Bold; features: { "tnum": 1 } }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: knob.d.value >= 0; text: knob.d.label; color: Theme.pillDim
            font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
    }
}
