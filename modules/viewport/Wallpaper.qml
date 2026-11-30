import QtQuick
import qs.core

// The wallpaper stack for one output: two slots and a transition shader between them.
// Idle: only the front slot is drawn. On a change the new wallpaper loads in the back slot,
// then shaders/wallfx.frag eats the old one away, then the slots swap.
Item {
    id: root
    required property var screenObj
    property bool hero: false
    property real t: 0

    property int front: 0
    property bool running: false
    property bool waiting: false
    property real prog: 0
    property color ember: "orange"
    property real seed: 0
    readonly property var frontSlot: front === 0 ? s0 : s1
    readonly property var backSlot: front === 0 ? s1 : s0

    Slot { id: s0; anchors.fill: parent; screenObj: root.screenObj; hero: root.hero; t: root.t; desc: Wall.current
        visible: root.front === 0 || root.running }
    Slot { id: s1; anchors.fill: parent; screenObj: root.screenObj; hero: root.hero; t: root.t; desc: null
        visible: root.front === 1 || root.running }

    Connections {
        target: Wall
        function onRequested(desc, ember) { root.begin(desc, ember) }
    }
    function begin(desc, ember) {
        if (running) finish()
        backSlot.desc = desc
        root.ember = ember
        root.seed = Math.random() * 100
        waiting = true
        check()
    }
    function check() { if (waiting && backSlot.ready) { waiting = false; running = true; prog = 0; run.restart() } }
    function finish() {
        run.stop()
        running = false
        front = 1 - front
        backSlot.desc = null          // frees the old texture
    }
    Connections { target: s0; function onReadyChanged() { root.check() } }
    Connections { target: s1; function onReadyChanged() { root.check() } }

    NumberAnimation { id: run; target: root; property: "prog"; from: 0; to: 1; duration: 1900; easing.type: Easing.Linear; onFinished: root.finish() }
    // a wallpaper that fails to load must not hang the change
    Timer { interval: 15000; running: root.waiting; onTriggered: { root.waiting = false; root.backSlot.desc = null } }

    ShaderEffectSource { id: oldSrc; sourceItem: root.frontSlot; live: true; smooth: true; visible: false }
    ShaderEffectSource { id: newSrc; sourceItem: root.backSlot; live: true; smooth: true; visible: false }

    ShaderEffect {
        anchors.fill: parent
        visible: root.running
        property var oldTex: oldSrc
        property var newTex: newSrc
        property real t: root.prog
        property real sw: width
        property real sh: height
        property real glow: 0.9
        property real seed: root.seed
        property real cell: 4
        property color ember: root.ember
        fragmentShader: Qt.resolvedUrl("../../shaders/wallfx.frag.qsb")
    }
}
