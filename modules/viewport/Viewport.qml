import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import qs.core
import qs.services

// The Viewport: a live procedural space scene drawn on the background layer of one output.
// Every output renders the same world from its own layout position, so the sky runs unbroken
// across the TV and both work monitors.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    readonly property string role: Desk.roleOf(modelData.name)
    readonly property bool hero: role === "viewport"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "black"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "glory-viewport"

    // The wallpaper is only visible when no tiled window sits on this output's active workspace.
    // While covered, the scene's clock is frozen, so the GPU renders nothing at all.
    readonly property var activeWs: Hyprland.monitorFor(modelData)?.activeWorkspace ?? null
    readonly property bool covered: activeWs !== null && activeWs.toplevels.values.some(t => !(t.lastIpcObject?.floating ?? false))
    readonly property bool busy: activeWs !== null && activeWs.toplevels.values.length > 0
    property real t: 0
    Binding { target: win; property: "t"; value: Scene.time; when: !win.covered }

    Item {
        id: stage
        anchors.fill: parent
        visible: !win.covered          // nothing under a tiled window is seen, so Qt skips rendering it altogether
        Wallpaper { anchors.fill: parent; screenObj: win.modelData; hero: win.hero; t: win.t; busy: win.busy
            tvBig: win.hero && Config.s.tvNowPlaying && Media.active && Media.playing }
        Loader { anchors.fill: parent; active: win.hero; source: "TvWidgets.qml" }
        Loader {
            anchors.fill: parent
            active: !win.hero && Config.s.desktopWidgets
            sourceComponent: DesktopWidgets { screenName: win.modelData.name; frozen: win.covered || Desk.gameMode }
        }
    }

    // debug: `qs -c glory ipc call viewport-HDMI-A-1 snap /tmp/x.png`
    IpcHandler {
        target: "viewport-" + win.modelData.name
        function snap(path: string): void { stage.grabToImage(r => r.saveToFile(path)) }
        function info(): string { return JSON.stringify({ busy: win.busy, covered: win.covered, ws: win.activeWs?.id ?? -1, wins: win.activeWs ? win.activeWs.toplevels.values.length : -1 }) }
        function snapSmall(path: string): void { stage.grabToImage(r => r.saveToFile(path), Qt.size(768, 432)) }
    }
}
