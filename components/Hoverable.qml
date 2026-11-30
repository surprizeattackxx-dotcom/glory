import QtQuick
import qs.core

// Hit area with hover/press state and a springy lift. Content goes inside; `lift` scales it.
MouseArea {
    id: root
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    property real hoverScale: 1.18
    property real lift: pressed ? 0.94 : containsMouse ? hoverScale : 1.0
    default property alias content: holder.data

    Item {
        id: holder
        anchors.fill: parent
        scale: root.lift
        transformOrigin: Item.Bottom
        Behavior on scale { SpringAnimation { spring: Motion.switchSpring.spring; damping: Motion.switchSpring.damping; epsilon: 0.002 } }
    }
}
