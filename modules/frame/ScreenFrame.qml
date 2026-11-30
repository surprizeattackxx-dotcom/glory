import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.core

// Screen frame (idea: DMS Frame / ambxst ScreenFrame): a thin band around the screen in
// Noctalia's surface colour, hanging off Noctalia's top bar, with rounded inner corners
// that match the window rounding. The pill islands sit right on its bottom edge.
// Click-through, on the Bottom layer (above the wallpaper, under windows and bars).
PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-frame"
    WlrLayershell.layer: WlrLayer.Bottom
    mask: Region {}

    // Noctalia's bar is 60 px on the work monitors; the TV has none
    readonly property real topIn: modelData.name === "HDMI-A-1" ? t : 60
    readonly property real t: Theme.px(Config.s.frameWidth)
    readonly property real rad: Theme.px(18)
    readonly property real w: width
    readonly property real h: height

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: Config.s.frameOpacity
        ShapePath {
            fillColor: Theme.base
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            // outer: the whole screen
            startX: 0; startY: 0
            PathLine { x: win.w; y: 0 }
            PathLine { x: win.w; y: win.h }
            PathLine { x: 0; y: win.h }
            PathLine { x: 0; y: 0 }
            // inner: rounded hole
            PathMove { x: win.t + win.rad; y: win.topIn }
            PathLine { x: win.w - win.t - win.rad; y: win.topIn }
            PathArc { x: win.w - win.t; y: win.topIn + win.rad; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.w - win.t; y: win.h - win.t - win.rad }
            PathArc { x: win.w - win.t - win.rad; y: win.h - win.t; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t + win.rad; y: win.h - win.t }
            PathArc { x: win.t; y: win.h - win.t - win.rad; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t; y: win.topIn + win.rad }
            PathArc { x: win.t + win.rad; y: win.topIn; radiusX: win.rad; radiusY: win.rad }
        }
        // hairline on the inner edge, like the pill's border
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18)
            strokeWidth: 1
            startX: win.t + win.rad; startY: win.topIn + 0.5
            PathLine { x: win.w - win.t - win.rad; y: win.topIn + 0.5 }
            PathArc { x: win.w - win.t - 0.5; y: win.topIn + win.rad; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.w - win.t - 0.5; y: win.h - win.t - win.rad }
            PathArc { x: win.w - win.t - win.rad; y: win.h - win.t - 0.5; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t + win.rad; y: win.h - win.t - 0.5 }
            PathArc { x: win.t + 0.5; y: win.h - win.t - win.rad; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t + 0.5; y: win.topIn + win.rad }
            PathArc { x: win.t + win.rad; y: win.topIn + 0.5; radiusX: win.rad; radiusY: win.rad }
        }
    }
}
