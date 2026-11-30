import QtQuick
import QtQuick.Shapes
import qs.core
import qs.services

// The pill's outline as a gauge (idea: ArchEclipse PillBorderMeter, GPL-3.0; reimplemented).
// Three nested strokes follow the stadium shape, each filling from the top centre
// down both sides to the bottom centre: CPU (outer) · VRAM · RAM (inner).
Item {
    id: g
    property real sw: Theme.px(1.6)
    property real gap: Theme.px(2.4)

    component Half: Shape {
        id: h
        property real inset: 0
        property real frac: 0
        property color tint: "white"
        property bool mirror: false
        readonly property real r: Math.max(1, height / 2 - inset)
        readonly property real run: Math.max(0, width / 2 - height / 2)
        readonly property real len: 2 * run + Math.PI * r
        property real f: Math.max(0, Math.min(1, frac))
        anchors.fill: parent
        opacity: f > 0.01 ? 1 : 0
        layer.enabled: true
        layer.samples: 4
        transform: Scale { origin.x: h.width / 2; xScale: h.mirror ? -1 : 1 }
        Behavior on f { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
        ShapePath {
            strokeWidth: g.sw
            strokeColor: h.tint
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            strokeStyle: ShapePath.DashLine
            // dash trick: one dash of the filled length, then a gap longer than the path
            dashPattern: [Math.max(0.01, h.f * h.len / g.sw), (h.len * 2 + 10) / g.sw]
            startX: h.width / 2; startY: h.inset
            PathLine { x: h.width - h.height / 2; y: h.inset }
            PathArc { x: h.width - h.height / 2; y: h.height - h.inset; radiusX: h.r; radiusY: h.r }
            PathLine { x: h.width / 2; y: h.height - h.inset }
        }
    }

    component Ring: Item {
        property real inset: 0
        property real frac: 0
        property color tint: "white"
        anchors.fill: parent
        Half { inset: parent.inset; frac: parent.frac; tint: parent.tint }
        Half { inset: parent.inset; frac: parent.frac; tint: parent.tint; mirror: true }
    }

    readonly property real i0: sw / 2 + Theme.px(0.5)
    Ring { visible: Config.s.gaugeCpu; inset: g.i0; frac: Stats.cpu; tint: Stats.cpuTemp >= 85 ? Theme.error : Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.95) }
    Ring { visible: Config.s.gaugeVram; inset: g.i0 + g.gap; frac: Stats.vram
        tint: Stats.vram >= 0.9 ? Theme.error : Stats.vram >= 0.75 ? Theme.warn : Qt.rgba(1, 1, 1, 0.55) }
    Ring { visible: Config.s.gaugeRam; inset: g.i0 + g.gap * 2; frac: Stats.ram; tint: Qt.rgba(1, 1, 1, 0.22) }
}
