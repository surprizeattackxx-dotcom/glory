import QtQuick
import qs.core
import qs.services

// Holographic HUD overlay (activated when Theme.skin === "holo" && !Desk.gameMode).
// Renders a subtle scanline/sweep shader + crisp corner bracket ticks.
Item {
    id: root
    property real bracketLen: Theme.px(10)
    property real intensity: 1.0
    property bool brackets: true

    visible: (Theme.skin === "holo" || Theme.skin === "crt") && !Desk.gameMode
    anchors.fill: parent

    property real elapsed: 0
    FrameAnimation {
        running: root.visible && Config.s.motion > 0
        onTriggered: root.elapsed += frameTime
    }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/holo.frag.qsb")
        readonly property color colPrimary: Theme.primary
        readonly property color colSecondary: Theme.secondary
        readonly property vector4d geom: Qt.vector4d(Math.max(1, root.width), Math.max(1, root.height), root.elapsed, root.intensity)
    }

    // Crisp HUD corner brackets (top-left, top-right, bottom-left, bottom-right)
    Repeater {
        model: (root.brackets && Theme.skin === "holo") ? 4 : 0
        delegate: Item {
            required property int index
            readonly property bool isRight: index % 2 === 1
            readonly property bool isBottom: index >= 2
            readonly property real pad: Theme.px(3)
            readonly property real len: Math.min(root.bracketLen, root.width * 0.2, root.height * 0.35)
            readonly property real thick: Math.max(1.5, Theme.px(1.4))
            x: isRight ? root.width - len - pad : pad
            y: isBottom ? root.height - len - pad : pad
            width: len; height: len
            Rectangle {
                x: 0; y: isBottom ? parent.height - thick : 0
                width: parent.width; height: thick
                color: isRight ? Theme.secondary : Theme.primary
                opacity: 0.75 * root.intensity
            }
            Rectangle {
                x: isRight ? parent.width - thick : 0; y: 0
                width: thick; height: parent.height
                color: isRight ? Theme.secondary : Theme.primary
                opacity: 0.75 * root.intensity
            }
        }
    }
}
