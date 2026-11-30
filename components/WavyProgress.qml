import QtQuick
import qs.core
import qs.services

// Wavy progress: a ring (default) or a line. The filled part wiggles as a travelling
// sine; with `music: true` the wiggle grows with the bass and goes flat when paused.
ShaderEffect {
    id: root
    property real progress: 0
    property bool line: false
    property real stroke: 2
    property real amp: line ? 3 : 1.2            // px at rest
    property real waves: line ? 28 : 7           // ring: waves around, line: px per wave
    property bool music: false                   // tie the wiggle to Wave levels / playing
    property bool moving: true
    property color fill: Theme.primary
    property color track: Qt.rgba(1, 1, 1, 0.16)

    readonly property real bass: music ? ((Wave.levels[0] ?? 0) + (Wave.levels[1] ?? 0) + (Wave.levels[2] ?? 0)) / 3 : 0
    property real liveAmp: (music && !Media.playing) || !moving || Motion.scale === 0 ? 0 : amp * (music ? 0.45 + bass * 0.8 : 1)
    Behavior on liveAmp { NumberAnimation { duration: 140 } }
    property real phase: 0
    NumberAnimation on phase { from: 0; to: Math.PI * 2; duration: 1600; loops: Animation.Infinite; running: root.visible && root.liveAmp > 0.01 }

    property vector4d geo: Qt.vector4d(width, height, line ? 1 : 0, stroke)
    property vector4d wave: Qt.vector4d(progress, liveAmp, waves, phase)
    property vector4d fillCol: Qt.vector4d(fill.r * fill.a, fill.g * fill.a, fill.b * fill.a, fill.a)
    property vector4d trackCol: Qt.vector4d(track.r * track.a, track.g * track.a, track.b * track.a, track.a)
    fragmentShader: Qt.resolvedUrl("../shaders/wavy.v1.frag.qsb")
}
