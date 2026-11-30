import QtQuick
import qs.core

// Frosted surface: translucent fill (Hyprland blurs behind the layer), hairline edge, top specular line.
Item {
    id: root
    property real radius: Theme.rCard
    property color fill: Theme.glass
    property bool specular: true
    property alias border: edge

    Rectangle {
        id: edge
        anchors.fill: parent
        radius: root.radius
        color: root.fill
        border.width: 1
        border.color: Theme.hairline
        Behavior on color { ColorAnimation { duration: Motion.colour } }
    }
    // specular: a bright hairline fading out along the top edge
    Rectangle {
        visible: root.specular
        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: root.radius * 0.7; rightMargin: root.radius * 0.7 }
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.highlight }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
