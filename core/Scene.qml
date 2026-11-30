pragma Singleton
import QtQuick
import Quickshell

// The live scene's clock and mood. Everything else (Theme, UI accents) derives from here,
// so the shell always matches the sky behind it.
Singleton {
    id: root

    // -- time ---------------------------------------------------------------
    property real time: 0                 // seconds the scene has been alive (drives drift/twinkle)
    property real fps: 24
    property bool running: true           // paused when the TV shows something fullscreen
    property real hourOverride: -1        // `qs ipc call scene hour 21.5` to preview a time of day
    readonly property real hour: hourOverride >= 0 ? hourOverride : clock.hours + clock.minutes / 60 + clock.seconds / 3600

    SystemClock { id: clock; precision: SystemClock.Seconds }

    Timer {
        interval: 1000 / root.fps
        running: root.running
        repeat: true
        onTriggered: root.time += interval / 1000
    }

    // -- mood keyframes -----------------------------------------------------
    // [A deep space, B nebula one, C nebula two, D atmosphere/starlight, sun direction]
    readonly property var night: ["#04050d", "#23277a", "#5a2487", "#6aa2ff", [-0.55, 0.35, 0.55]]
    readonly property var dawn:  ["#0a0914", "#b8602f", "#74305f", "#ffb078", [-0.85, 0.12, 0.45]]
    readonly property var day:   ["#050d1c", "#1c5aa6", "#168694", "#7fd2ff", [-0.35, 0.55, 0.75]]
    readonly property var dusk:  ["#0a0614", "#b0305f", "#52288f", "#ff8c5e", [0.85, 0.15, 0.45]]

    function keyframes() {
        // hour, mood
        return [[0, night], [5.0, night], [6.8, dawn], [9.0, day], [16.5, day], [18.5, dusk], [20.8, night], [24, night]]
    }
    function mix(c1, c2, t) {
        const a = Qt.color(c1), b = Qt.color(c2)
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
    }
    function smooth(t) { return t * t * (3 - 2 * t) }

    // pick the two neighbouring keyframes and blend
    readonly property var blend: {
        const k = keyframes(), h = hour
        let i = 0
        while (i < k.length - 2 && h >= k[i + 1][0]) i++
        const t = smooth(Math.max(0, Math.min(1, (h - k[i][0]) / (k[i + 1][0] - k[i][0]))))
        const m0 = k[i][1], m1 = k[i + 1][1]
        return {
            a: mix(m0[0], m1[0], t), b: mix(m0[1], m1[1], t), c: mix(m0[2], m1[2], t), d: mix(m0[3], m1[3], t),
            sun: Qt.vector3d(m0[4][0] + (m1[4][0] - m0[4][0]) * t, m0[4][1] + (m1[4][1] - m0[4][1]) * t, m0[4][2] + (m1[4][2] - m0[4][2]) * t)
        }
    }

    // an image wallpaper replaces the time-of-day palette: { a, b, c, d } or null
    property var override: null
    property color colA: override ? override.a : blend.a
    property color colB: override ? override.b : blend.b
    property color colC: override ? override.c : blend.c
    property color colD: override ? override.d : blend.d
    Behavior on colA { ColorAnimation { duration: 900 } }
    Behavior on colB { ColorAnimation { duration: 900 } }
    Behavior on colC { ColorAnimation { duration: 900 } }
    Behavior on colD { ColorAnimation { duration: 900 } }
    readonly property vector3d sun: blend.sun

    readonly property string phase: hour < 5 || hour >= 20.8 ? "night" : hour < 9 ? "dawn" : hour < 16.5 ? "day" : "dusk"

    // slow smooth colour change when the hour moves; fade instead of snapping
    Behavior on hourOverride { enabled: false }
}
