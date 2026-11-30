import QtQuick
import QtQuick.Shapes

// Tiny line + area chart for a list of numbers.
Item {
    id: sp
    property var values: []
    property real max: -1            // <= 0: auto scale
    property color color: "white"
    property real lineWidth: 1.5
    implicitWidth: 80
    implicitHeight: 20

    readonly property real peak: max > 0 ? max : Math.max(1e-6, ...(values.length ? values : [1]))
    readonly property var pts: {
        const v = values, n = v.length
        if (n < 2) return []
        const out = []
        for (let i = 0; i < n; i++)
            out.push(Qt.point(i / (n - 1) * width, height - Math.min(1, v[i] / peak) * (height - lineWidth) - lineWidth / 2))
        return out
    }

    Shape {
        anchors.fill: parent
        visible: sp.pts.length > 1
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: sp.height
                GradientStop { position: 0; color: Qt.rgba(sp.color.r, sp.color.g, sp.color.b, 0.28) }
                GradientStop { position: 1; color: Qt.rgba(sp.color.r, sp.color.g, sp.color.b, 0.0) }
            }
            startX: 0; startY: sp.height
            PathPolyline { path: [Qt.point(0, sp.height)].concat(sp.pts).concat([Qt.point(sp.width, sp.height)]) }
        }
        ShapePath {
            strokeColor: sp.color
            strokeWidth: sp.lineWidth
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathPolyline { path: sp.pts }
        }
    }
}
