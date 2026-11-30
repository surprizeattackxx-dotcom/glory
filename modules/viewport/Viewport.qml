import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.core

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

    // Where the planet hangs in layout pixels: on the TV, low and right of centre
    readonly property point planetAt: Qt.point(4720, 1010)
    readonly property real planetR: 610

    ShaderEffect {
        id: sky
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../../shaders/space.frag.qsb")

        property color colA: Scene.colA
        property color colB: Scene.colB
        property color colC: Scene.colC
        property color colD: Scene.colD
        property vector4d geo: Qt.vector4d(win.modelData.x, win.modelData.y, win.modelData.width, win.modelData.height)
        property vector4d misc: Qt.vector4d(Scene.time, win.hero ? 0.0 : 1.0, 1.0, 1.0)
        property vector4d planet: Qt.vector4d(win.planetAt.x, win.planetAt.y, win.planetR, Scene.time * 0.012)
        property vector4d sun: Qt.vector4d(Scene.sun.x, Scene.sun.y, Scene.sun.z, 0)

        // render low, upscale: a 4K full-screen fbm shader is wasted on soft nebulae
        readonly property real renderScale: win.hero ? 0.6 : 0.4
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil(width * renderScale), Math.ceil(height * renderScale))
    }

    // debug: `qs -c glory ipc call viewport-HDMI-A-1 snap /tmp/x.png`
    IpcHandler {
        target: "viewport-" + win.modelData.name
        function snap(path: string): void { sky.grabToImage(r => r.saveToFile(path)) }
    }
}
