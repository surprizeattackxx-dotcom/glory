pragma Singleton
import QtQuick
import Quickshell

// Motion tokens. One spring "progress" value per widget drives everything it animates.
Singleton {
    id: root

    readonly property real scale: Desk.gameMode ? 0 : Config.s.motion                         // 1 normal, 0.5 reduced, 0 off (game mode)
    function ms(n) { return Math.round(n * scale) }

    readonly property int hover: ms(120)
    readonly property int colour: ms(600)
    readonly property int crossfade: ms(1200)
    readonly property int panelClose: ms(200)

    // M3 emphasized curves
    readonly property var decel:  [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
    readonly property var accel:  [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]

    // spring presets (SpringAnimation: spring, damping, mass)
    readonly property var panelSpring:  ({ spring: 3.2, damping: 0.28 })
    readonly property var switchSpring: ({ spring: 4.0, damping: 0.35 })
    readonly property var toastSpring:  ({ spring: 3.5, damping: 0.30 })
    readonly property var islandSpring: ({ spring: 4.4, damping: 0.34 })
}
