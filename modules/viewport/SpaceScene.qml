import QtQuick
import qs.core
import qs.services

// Procedural world for one output (shaders/space.frag, aurora.frag, horizon.frag).
ShaderEffect {
    id: sky
    required property var screenObj
    property string sceneId: "space"
    property bool hero: false
    property real t: 0

    readonly property point planetAt: Qt.point(4720, 1010)
    readonly property real planetR: 610

    fragmentShader: Qt.resolvedUrl("../../shaders/" + sceneId + ".frag.qsb")
    property color colA: Scene.colA
    property color colB: Scene.colB
    property color colC: Scene.colC
    property color colD: Scene.colD
    property vector4d geo: Qt.vector4d(screenObj.x, screenObj.y, screenObj.width, screenObj.height)
    property vector4d misc: Qt.vector4d(t, hero ? 0.0 : 1.0, 1.0, 1.0)
    property vector4d planet: Qt.vector4d(planetAt.x, planetAt.y, planetR, t * 0.012)
    property vector4d sun: Qt.vector4d(Scene.sun.x, Scene.sun.y, Scene.sun.z, 0)
    property vector4d audio: Qt.vector4d(Wave.bassAvg, Wave.levels[0] ?? 0, Wave.levels[3] ?? 0, Wave.levels[6] ?? 0)

    // render low, upscale: a 4K full-screen fbm shader is wasted on soft nebulae
    readonly property real renderScale: hero ? 0.55 : 0.35
    layer.enabled: true
    layer.smooth: true
    layer.textureSize: Qt.size(Math.ceil(width * renderScale), Math.ceil(height * renderScale))
}
