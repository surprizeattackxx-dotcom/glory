import QtQuick
import Quickshell.Widgets
import qs.core
import qs.services

// Frosted glass fill: a soft slice of the current wallpaper, lined up with where this item sits on the
// screen, plus a tint. Same idea as Noctalia's xray blur (wallpaper only), done in-process because
// Hyprland's layer blur wouldn't take on the pill window. The 480 px thumbnails blow up soft.
// Parent it to a rounded item; give it the screen and the window's top edge (screen px).
ClippingRectangle {
    id: f
    property var hostScreen: null
    property real hostWinY: 0
    property real tick: 0                       // change it to re-measure (an item that moves while animating)
    property color tint: Theme.pitchBase
    property real tintAlpha: 0.55
    anchors.fill: parent
    color: "transparent"

    readonly property var d: hostScreen ? Wall.descFor(hostScreen.name) : null
    readonly property string src: d && d.path ? (WallMore.thumbOf(d.path) || "file://" + d.path) : ""
    readonly property point pos: { void tick; void width; void height; void hostWinY; const p = mapToItem(null, 0, 0); return Qt.point(p.x, p.y + hostWinY) }

    Image {
        visible: f.src !== ""
        x: -f.pos.x; y: -f.pos.y
        width: f.hostScreen?.width ?? 0; height: f.hostScreen?.height ?? 0
        source: f.src
        sourceSize: Qt.size(480, 270)
        fillMode: Image.PreserveAspectCrop
        smooth: true; asynchronous: true
    }
    // a veil that sets the glass colour; without a wallpaper image it is all there is
    Rectangle { anchors.fill: parent; color: Qt.rgba(f.tint.r, f.tint.g, f.tint.b, f.src !== "" ? f.tintAlpha : 0.5) }
}
