import QtQuick
import QtQuick.Shapes
import qs.core

// A tab that grows out of a screen edge (shiori-style): rounded outer corners
// and concave "ears" where it meets the edge, so it reads as part of the frame.
//   edge: "bottom" (default) or "top". Content goes inside, in the body area.
Item {
    id: root
    property string edge: "bottom"
    property real radius: Theme.px(18)
    property real ear: Theme.px(18)
    property color fill: Theme.frame
    property color line: Theme.hairline
    default property alias content: body.data
    readonly property alias body: body

    // the shape spans the ears too; the body sits between them
    implicitWidth: body.implicitWidth + ear * 2

    Shape {
        id: shape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale { origin.y: shape.height / 2; yScale: root.edge === "top" ? -1 : 1 }
        ShapePath {
            fillColor: root.fill
            strokeColor: root.line
            strokeWidth: 1
            // start at the edge, left of the left ear
            startX: 0; startY: root.h
            PathArc { x: root.ear; y: root.h - root.ear; radiusX: root.ear; radiusY: root.ear; direction: PathArc.Counterclockwise }
            PathLine { x: root.ear; y: root.radius }
            PathArc { x: root.ear + root.radius; y: 0; radiusX: root.radius; radiusY: root.radius }
            PathLine { x: root.w - root.ear - root.radius; y: 0 }
            PathArc { x: root.w - root.ear; y: root.radius; radiusX: root.radius; radiusY: root.radius }
            PathLine { x: root.w - root.ear; y: root.h - root.ear }
            PathArc { x: root.w; y: root.h; radiusX: root.ear; radiusY: root.ear; direction: PathArc.Counterclockwise }
            PathLine { x: 0; y: root.h }
        }
    }
    readonly property real w: width
    readonly property real h: height

    Item {
        id: body
        anchors { fill: parent; leftMargin: root.ear; rightMargin: root.ear }
        implicitWidth: childrenRect.width
    }
}
