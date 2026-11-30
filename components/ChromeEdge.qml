import QtQuick
import qs.core
import qs.services

// Prism edge light on a rounded shape (chromeedge shader from sudarshanmg/liquid-glass, MIT).
// The light points from the shape's centre toward the cursor and glides there on a spring.
ShaderEffect {
    id: root
    property real radius: Theme.px(22)
    property real restIntensity: 0.5
    property real bandScale: 0.5
    property var screen: null                 // to turn global cursor px into this item's frame
    property real windowY: 0
    anchors.fill: parent
    visible: Config.s.edgeLight && !Desk.gameMode

    Component.onCompleted: CursorPos.users++
    Component.onDestruction: CursorPos.users--

    readonly property point centre: { void root.x; void root.width; void root.height; const p = mapToItem(null, width / 2, height / 2); return Qt.point(p.x + (screen?.x ?? 0), p.y + windowY + (screen?.y ?? 0)) }
    readonly property real cursorAngle: Math.atan2((CursorPos.x - centre.x) / Math.max(1, width / 2), -(CursorPos.y - centre.y) / Math.max(1, height / 2))
    property real target_: -Math.PI / 4
    property real lightAngle: -Math.PI / 4
    Behavior on lightAngle { SpringAnimation { spring: 3.0; damping: 0.32; epsilon: 0.002 } }
    onCursorAngleChanged: {
        let d = (cursorAngle - target_) % (2 * Math.PI)
        if (d > Math.PI) d -= 2 * Math.PI
        if (d < -Math.PI) d += 2 * Math.PI
        target_ += d
        lightAngle = target_
    }

    fragmentShader: Qt.resolvedUrl("../shaders/chromeedge.v1.frag.qsb")
    property vector2d itemSize: Qt.vector2d(width, height)
    property vector2d rectPos: Qt.vector2d(0, 0)
    property vector2d rectSize: Qt.vector2d(width, height)
    property vector4d radii: Qt.vector4d(radius, radius, radius, radius)
    property real edgeOffset: -0.75
    property real angle: lightAngle
    property real intensity: restIntensity
    property real echo: 1
    property real bloomOut: 0
    property vector4d occ0: Qt.vector4d(0, 0, 0, 0)
    property vector4d occ1: Qt.vector4d(0, 0, 0, 0)
    property vector4d occ2: Qt.vector4d(0, 0, 0, 0)
    property vector4d occ3: Qt.vector4d(0, 0, 0, 0)
    property vector4d tintCol: Qt.vector4d(0, 0, 0, 0)
}
