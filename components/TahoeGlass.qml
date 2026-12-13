import QtQuick
import Quickshell.Widgets
import qs.core

// macOS Tahoe "Liquid Glass" material, in-process: a soft slice of the wallpaper behind the item (FrostFill),
// a light veil, a faint top sheen and a thin bright rim. Measured against Tahoe 26 running with Metal in a
// VM (dock and Control Center on the Lake Tahoe wallpaper). Fill a rounded parent with it.
Item {
    id: g
    property real radius: 0
    property var hostScreen: null
    property real hostWinY: 0
    property real tick: 0
    property color tint: Qt.rgba(0.08, 0.10, 0.14, 1)      // dark glass (Control Center tiles)
    property real tintAlpha: 0.16
    property real wash: 0.07                                // white lift on top of the frost
    property real rim: 0.34                                 // rim brightness
    property bool active: false                             // pressed/hover lift
    // optional: a blurred snapshot of the whole screen, scaled by backK (see ControlCenterTahoe). With it the
    // glass shows what is really behind it (windows too); without it, the wallpaper (FrostFill).
    property Item backdrop: null
    property real backK: 0.25
    anchors.fill: parent

    FrostFill { visible: g.backdrop === null; radius: g.radius; hostScreen: g.hostScreen; hostWinY: g.hostWinY; tick: g.tick; tint: g.tint; tintAlpha: g.tintAlpha }
    ClippingRectangle {
        id: clipBox
        visible: g.backdrop !== null
        anchors.fill: parent; radius: g.radius; color: "transparent"
        readonly property point pos: { void g.tick; void g.width; void g.height; void g.hostWinY; const p = g.mapToItem(null, 0, 0); return Qt.point(p.x, p.y + g.hostWinY) }
        ShaderEffectSource {
            anchors.fill: parent
            sourceItem: g.backdrop
            hideSource: true
            sourceRect: Qt.rect(clipBox.pos.x * g.backK, clipBox.pos.y * g.backK, g.width * g.backK, g.height * g.backK)
            smooth: true
        }
        Rectangle { anchors.fill: parent; color: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, g.tintAlpha) }
    }
    Rectangle {
        anchors.fill: parent; radius: g.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, g.wash + (g.active ? 0.06 : 0) + 0.04) }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, g.wash + (g.active ? 0.06 : 0)) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, g.wash * 0.6 + (g.active ? 0.06 : 0)) }
        }
    }
    // rim: bright hairline, a touch stronger on the top half (light from above)
    Rectangle { anchors.fill: parent; radius: g.radius; color: "transparent"; border.width: Math.max(1, Theme.t(0.75)); border.color: Qt.rgba(1, 1, 1, g.rim * 0.7) }
    Item {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: parent.height / 2; clip: true
        Rectangle { width: parent.width; height: g.height; radius: g.radius; color: "transparent"
            border.width: Math.max(1, Theme.t(0.75)); border.color: Qt.rgba(1, 1, 1, g.rim * 0.45) }
    }
}
