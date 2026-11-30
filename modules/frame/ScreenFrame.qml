import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services

// Screen frame (idea: DMS Frame / ambxst ScreenFrame): a thin band around the screen in
// Noctalia's surface colour, hanging off Noctalia's top bar, with rounded inner corners
// that match the window rounding. The pill islands sit right on its bottom edge.
// Also the window edge light (after sudarshanmg/liquid-glass effects/EdgeLight.qml, MIT): a thin
// prism rim on every window of this screen's workspace; on the focused one the light follows
// the cursor. One click-through Top-layer surface does both, so the light costs no extra memory.
// Hidden for fullscreen windows and in game mode.
PanelWindow {
    id: win
    required property var modelData
    property bool framed: true
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-frame"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region {}

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
    readonly property HyprlandWorkspace workspace: monitor ? monitor.activeWorkspace : null
    readonly property bool fullscreen: workspace?.hasFullscreen ?? false
    readonly property bool lit: Config.s.edgeLight && !Desk.gameMode && !fullscreen && workspace !== null
    // windows here, back to front: tiled first, then floating by focus recency
    readonly property var windows: {
        const ws = workspace
        if (!ws || !lit) return []
        const out = []
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject
            if (t.workspace !== ws || !o || !o.at || !o.mapped || o.hidden) continue
            out.push(t)
        }
        out.sort((a, b) => {
            const fa = a.lastIpcObject.floating ? 1 : 0, fb = b.lastIpcObject.floating ? 1 : 0
            if (fa !== fb) return fa - fb
            return b.lastIpcObject.focusHistoryID - a.lastIpcObject.focusHistoryID
        })
        return out
    }
    // IPC geometry is only as fresh as the last refresh: refresh on Hyprland events, and poll
    // a little while lit to catch drags and resizes (they emit no events)
    Connections { target: Hyprland; enabled: win.lit; function onRawEvent() { refreshDebounce.restart() } }
    Timer { id: refreshDebounce; interval: 16; onTriggered: Hyprland.refreshToplevels() }
    Timer { interval: 150; running: win.lit && win.windows.length > 0; repeat: true; onTriggered: Hyprland.refreshToplevels() }
    Component.onCompleted: CursorPos.users++
    Component.onDestruction: CursorPos.users--
    property real switchFade: 1
    onWorkspaceChanged: { switchFade = 0; fadeIn.restart() }
    NumberAnimation { id: fadeIn; target: win; property: "switchFade"; to: 1; duration: 420; easing.type: Easing.OutCubic }
    readonly property real rounding: 20

    // Noctalia's bar is 60 px on the work monitors; the TV (or standalone mode) has none
    readonly property bool isTv: Desk.isViewport(modelData.name)
    readonly property real topIn: (isTv || !Desk.hasNoctalia) ? t : 60
    readonly property real t: Theme.px(Config.s.frameWidth)
    readonly property real outerTop: (isTv || !Desk.hasNoctalia) ? 0 : topIn
    readonly property real rad: Theme.px(18)
    readonly property real w: width
    readonly property real h: height

    Shape {
        anchors.fill: parent
        visible: win.framed && !win.fullscreen
        preferredRendererType: Shape.CurveRenderer
        opacity: Config.s.frameOpacity
        ShapePath {
            fillColor: Theme.base
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            // outer: the screen below Noctalia's bar (this layer is above the bar, so never paint over it)
            startX: 0; startY: win.outerTop
            PathLine { x: win.w; y: win.outerTop }
            PathLine { x: win.w; y: win.h }
            PathLine { x: 0; y: win.h }
            PathLine { x: 0; y: win.outerTop }
            // inner: the hole. Square at the top: windows start under Noctalia's bar, and this
            // layer sits above them, so nothing may be drawn across their top edge.
            PathMove { x: win.t; y: win.outerTop }
            PathLine { x: win.w - win.t; y: win.outerTop }
            PathLine { x: win.w - win.t; y: win.h - win.t - win.rad }
            PathArc { x: win.w - win.t - win.rad; y: win.h - win.t; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t + win.rad; y: win.h - win.t }
            PathArc { x: win.t; y: win.h - win.t - win.rad; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t; y: win.outerTop }
        }
        // hairline on the inner edge, like the pill's border
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18)
            strokeWidth: 1
            startX: win.w - win.t - 0.5; startY: win.outerTop
            PathLine { x: win.w - win.t - 0.5; y: win.h - win.t - win.rad }
            PathArc { x: win.w - win.t - win.rad; y: win.h - win.t - 0.5; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t + win.rad; y: win.h - win.t - 0.5 }
            PathArc { x: win.t + 0.5; y: win.h - win.t - win.rad; radiusX: win.rad; radiusY: win.rad }
            PathLine { x: win.t + 0.5; y: win.outerTop }
        }
    }

    // ---- edge light on every window ----
    Repeater {
        model: ScriptModel { values: win.windows }
        delegate: Item {
            id: w
            required property var modelData
            required property int index
            readonly property var ipc: modelData.lastIpcObject
            readonly property int margin: 12
            readonly property bool focused: modelData.activated
            readonly property string appCls: (ipc.class ?? modelData.wayland?.appId ?? "").toLowerCase()
            readonly property string appTitle: (modelData.title ?? "").toLowerCase()
            readonly property bool privAlert: Config.s.privacy && (Privacy.micApps.concat(Privacy.videoApps)).some(a => {
                const al = a.toLowerCase()
                return al && (w.appCls.includes(al) || al.includes(w.appCls) || w.appTitle.includes(al))
            })
            readonly property bool approveAlert: {
                const cur = Approvals.current
                if (!cur) return false
                const where = (cur.where ?? "").toLowerCase()
                return (where && w.appTitle.includes(where)) || /kitty|foot|alacritty|wezterm|ghostty|konsole/.test(w.appCls)
            }
            readonly property color alertColor: privAlert ? Theme.error : approveAlert ? Theme.primary : "transparent"
            property real alertStrength: (privAlert || approveAlert) ? 0.72 : 0.0
            Behavior on alertStrength { NumberAnimation { duration: 280 } }
            x: ipc.at[0] - win.modelData.x - margin
            y: ipc.at[1] - win.modelData.y - margin
            width: ipc.size[0] + 2 * margin
            height: ipc.size[1] + 2 * margin
            Behavior on x { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }
            Behavior on y { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }
            Behavior on width { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }
            Behavior on height { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }
            opacity: 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
            // windows stacked above this one hide its light
            function occluder(i) {
                const above = win.windows.slice(w.index + 1)
                if (i >= above.length) return Qt.vector4d(0, 0, 0, 0)
                const o = above[i].lastIpcObject
                return Qt.vector4d(o.at[0] - win.modelData.x - w.x - 1, o.at[1] - win.modelData.y - w.y - 1, o.size[0] + 2, o.size[1] + 2)
            }
            // focused: the light points from the window's centre toward the cursor, on a spring;
            // others keep a still light at the top-left. Gaining focus sends a glint round the rim.
            readonly property real cursorAngle: Math.atan2(
                (CursorPos.x - (ipc.at[0] + ipc.size[0] / 2)) / Math.max(1, ipc.size[0] / 2),
                -(CursorPos.y - (ipc.at[1] + ipc.size[1] / 2)) / Math.max(1, ipc.size[1] / 2))
            property real target_: -Math.PI / 4
            property real lightAngle: -Math.PI / 4
            Behavior on lightAngle { enabled: Motion.scale > 0; SpringAnimation { spring: 3.0; damping: 0.32; epsilon: 0.002 } }
            function aim(a) {
                let d = (a - target_) % (2 * Math.PI)
                if (d > Math.PI) d -= 2 * Math.PI
                if (d < -Math.PI) d += 2 * Math.PI
                target_ += d
                lightAngle = target_
            }
            onCursorAngleChanged: if (focused) aim(cursorAngle)
            Component.onCompleted: { opacity = 1; aim(focused ? cursorAngle : -Math.PI / 4) }
            onFocusedChanged: {
                if (!focused) { aim(-Math.PI / 4); return }
                aim(cursorAngle)
                if (Motion.scale > 0) { target_ += 2 * Math.PI; lightAngle = target_ }
            }
            ShaderEffect {
                anchors.fill: parent
                opacity: win.switchFade
                fragmentShader: Qt.resolvedUrl("../../shaders/chromeedge.v1.frag.qsb")
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector2d rectPos: Qt.vector2d(w.margin, w.margin)
                property vector2d rectSize: Qt.vector2d(width - 2 * w.margin, height - 2 * w.margin)
                property vector4d radii: Qt.vector4d(win.rounding, win.rounding, win.rounding, win.rounding)
                property real edgeOffset: 0
                property real bandScale: 1
                property real echo: 1
                property real bloomOut: 1
                property real angle: w.lightAngle
                property real intensity: (w.privAlert || w.approveAlert) ? Math.max(w.focused ? 0.88 : 0.62, 0.62) : (w.focused ? 0.78 : 0.28)
                Behavior on intensity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                property vector4d occ0: w.occluder(0)
                property vector4d occ1: w.occluder(1)
                property vector4d occ2: w.occluder(2)
                property vector4d occ3: w.occluder(3)
                property vector4d tintCol: Qt.vector4d(w.alertColor.r, w.alertColor.g, w.alertColor.b, w.alertStrength)
            }
        }
    }
}
