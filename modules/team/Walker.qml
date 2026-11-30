import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services
import Quickshell.Io

// The leader walks along the top edge of your active window (or along the dock when no window is there)
// and hops to the next window when focus moves. Click-through everywhere except the sprite itself.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-walker"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region { item: body }

    readonly property var mon: Hyprland.monitorFor(screen)
    readonly property bool hidden: (mon?.activeWorkspace?.hasFullscreen ?? false) || Desk.gameMode || Poke.lead === null

    // ---- what to stand on ----------------------------------------------------------------
    readonly property var topWin: Hyprland.activeToplevel
    readonly property var geo: topWin && topWin.monitor?.name === screen.name ? topWin.lastIpcObject : null
    // a window pinned to the top of the screen leaves no room above it: use the dock as the ledge then
    readonly property bool onWindow: geo !== null && geo.at !== undefined && geo.size !== undefined && geo.size[0] > 200
        && (geo.at[1] - mon.y) > body.height + Theme.px(70)
    readonly property string key: onWindow ? String(topWin.address) : "dock"
    readonly property real edgeY: onWindow ? geo.at[1] - mon.y : height - Theme.px(46) - Theme.px(20)
    readonly property real minX: onWindow ? geo.at[0] - mon.x + Theme.px(24) : Theme.px(40)
    readonly property real maxX: onWindow ? geo.at[0] - mon.x + geo.size[0] - Theme.px(24) - body.width : width - Theme.px(40) - body.width

    // keep window geometry fresh
    Timer { interval: 1200; running: !win.hidden; repeat: true; onTriggered: Hyprland.refreshToplevels() }

    // ---- state -------------------------------------------------------------------------
    property real px: width / 2
    property real py: edgeY - body.height
    property int dir: 1
    property bool idle: false
    property string standingOn: ""
    property real hop: 1                     // 0..1 while jumping between edges
    property real fromX: 0
    property real fromY: 0
    property real toX: 0
    property real toY: 0
    property real bounce: 0                  // click reaction
    property bool speak: false

    onKeyChanged: {
        if (key === standingOn) return
        standingOn = key
        fromX = px; fromY = py
        toX = Math.max(minX, Math.min(maxX, px)); toY = edgeY - body.height
        hopAnim.restart()
    }
    NumberAnimation { id: hopAnim; target: win; property: "hop"; from: 0; to: 1; duration: 650; easing.type: Easing.InOutQuad }

    FrameAnimation {
        running: !win.hidden
        onTriggered: {
            if (win.hop < 1) {
                const h = win.hop
                win.px = win.fromX + (win.toX - win.fromX) * h
                win.py = win.fromY + (win.toY - win.fromY) * h - Math.sin(Math.PI * h) * Theme.px(90)
                return
            }
            // after landing, stay glued to the (possibly moving) edge
            win.py = win.edgeY - body.height
            if (win.idle) return
            win.px += win.dir * Theme.px(46) * frameTime
            if (win.px < win.minX) { win.px = win.minX; win.dir = 1 }
            if (win.px > win.maxX) { win.px = win.maxX; win.dir = -1 }
        }
    }
    // wander: pause now and then, sometimes turn around
    Timer {
        interval: 2600; running: !win.hidden; repeat: true
        onTriggered: {
            if (win.idle) { win.idle = false; interval = 2000 + Math.random() * 4000; return }
            if (Math.random() < 0.4) { win.idle = true; interval = 1400 + Math.random() * 2200 }
            else if (Math.random() < 0.3) win.dir = -win.dir
            else interval = 2000 + Math.random() * 4000
        }
    }

    // ---- the Pokemon -------------------------------------------------------------------
    Item {
        id: body
        visible: !win.hidden
        x: win.px
        y: win.py - win.bounce
        width: sprite.width; height: sprite.height
        AnimatedImage {
            id: sprite
            readonly property real sc: Math.max(1, Math.min(3, Theme.px(78) / Math.max(implicitWidth, implicitHeight, 1)))
            width: implicitWidth * sc; height: implicitHeight * sc
            smooth: false
            playing: !win.idle || win.speak
            source: Poke.lead ? (Poke.lead.gif ? "file://" + Poke.lead.gif : "file://" + Poke.lead.png) : ""
            // the Black/White front sprites face left
            mirror: win.dir > 0
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: { jump.restart(); win.speak = true; say.restart() }
            onDoubleClicked: Desk.teamOpen = true
        }
        // name tag on click
        Rectangle {
            visible: win.speak
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: Theme.px(6) }
            width: tag.implicitWidth + Theme.px(20); height: tag.implicitHeight + Theme.px(10); radius: height / 2
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.9); border.width: 1; border.color: Theme.hairline
            Text { id: tag; anchors.centerIn: parent; text: Poke.cap(Poke.lead?.name ?? "") + "  Lv " + (Poke.lead?.level ?? ""); color: Theme.text; font { family: Theme.fontMono; pixelSize: Theme.px(13) } }
        }
    }
    SequentialAnimation { id: jump
        NumberAnimation { target: win; property: "bounce"; to: Theme.px(34); duration: 130; easing.type: Easing.OutQuad }
        NumberAnimation { target: win; property: "bounce"; to: 0; duration: 180; easing.type: Easing.InQuad }
    }
    Timer { id: say; interval: 2200; onTriggered: win.speak = false }

    IpcHandler {
        target: "walker-debug"
        function status(): string {
            return JSON.stringify({ hidden: win.hidden, key: win.key, onWindow: win.onWindow, edgeY: win.edgeY, minX: win.minX, maxX: win.maxX, px: win.px, py: win.py, w: win.width, h: win.height, hop: win.hop, lead: Poke.lead?.name ?? null, spr: sprite.width + "x" + sprite.height, src: sprite.source.toString(), st: sprite.status, geo: win.geo })
        }
    }
}
