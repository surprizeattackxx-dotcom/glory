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
    property bool busy: false            // windows open on this output's workspace
    property bool tvBig: false

    property int front: 0
    property bool running: false
    property bool waiting: false
    property real prog: 0
    property color ember: "orange"
    property real seed: 0
    property string fieldPath: ""
    property string linePath: ""
    property bool outlineMode: false
    readonly property bool mapsLoaded: !outlineMode || (fieldImg.status === Image.Ready && lineImg.status === Image.Ready)
    readonly property var frontSlot: front === 0 ? s0 : s1
    readonly property var backSlot: front === 0 ? s1 : s0

    // s0 takes the starting wallpaper once; a live binding to Wall.current would
    // swap the FRONT image the moment a change is announced (black flash).
    Slot { id: s0; anchors.fill: parent; screenObj: root.screenObj; hero: root.hero; t: root.t; desc: null
        visible: root.front === 0 || root.running
        Component.onCompleted: desc = Wall.descFor(root.key) }
    Slot { id: s1; anchors.fill: parent; screenObj: root.screenObj; hero: root.hero; t: root.t; desc: null
        visible: root.front === 1 || root.running }

    readonly property string key: screenObj?.name ?? ""
    property int gen: -1
    property bool ready: false          // this output has everything loaded
    property bool goSent: false         // Wall said everyone may start
    Connections {
        target: Wall
        function onRequested(desc, ember, field, line, targets) { if (!targets.length || targets.indexOf(root.key) >= 0) root.begin(desc, ember, field, line) }
        function onGo(g) { if (g === root.gen) { root.goSent = true; root.check() } }
    }
    function begin(desc, ember, field, line) {
        if (running) finish()
        backSlot.desc = desc
        root.ember = ember
        root.fieldPath = field ?? ""
        root.linePath = line ?? ""
        root.outlineMode = root.fieldPath !== "" && root.linePath !== ""
        fieldImg.source = root.outlineMode ? "file://" + root.fieldPath : ""
        lineImg.source = root.outlineMode ? "file://" + root.linePath : ""
        root.seed = Math.random() * 100
        gen = Wall.syncGen
        ready = false; goSent = false
        Wall.syncJoin(key)
        waiting = true
        check()
    }
    function check() {
        if (!waiting) return
        // read the statuses directly: a status-changed handler can run before the
        // mapsLoaded / slot.ready bindings have caught up
        const maps = !outlineMode || (fieldImg.status === Image.Ready && lineImg.status === Image.Ready)
        const slotOk = backSlot.desc !== null && (backSlot.desc.kind !== "image" || backSlot.imageStatus === Image.Ready)
        if (!ready && slotOk && maps) { ready = true; Wall.syncReady(key, gen) }
        // (syncReady can emit go synchronously and start us from inside that call)
        if (waiting && ready && goSent) { waiting = false; running = true; prog = 0; run.restart() }
    }
    function finish() {
        run.stop()
        running = false
        front = 1 - front
        backSlot.desc = null          // frees the old texture
    }
    Connections { target: s0; function onReadyChanged() { root.check() } }
    Connections { target: s1; function onReadyChanged() { root.check() } }
    Connections { target: fieldImg; function onStatusChanged() { root.check() } }
    Connections { target: lineImg; function onStatusChanged() { root.check() } }

    Image { id: fieldImg; visible: false; asynchronous: true; source: "" }
    Image { id: lineImg; visible: false; asynchronous: true; source: "" }

    NumberAnimation { id: run; target: root; property: "prog"; from: 0; to: 1; duration: 1900; easing.type: Easing.Linear; onFinished: root.finish() }
    // Segmentation can take a few seconds on first use. If maps fail to load,
    // don't hang the wallpaper change: fall back to the colonies transition.
    Timer {
        interval: 30000; running: root.waiting
        onTriggered: {
            if (root.waiting && root.backSlot.ready) {
                root.outlineMode = false
                root.fieldPath = ""; root.linePath = ""
                fieldImg.source = ""; lineImg.source = ""
                root.check()
            } else { root.waiting = false; root.backSlot.desc = null }
        }
    }

    DepthFx { wp: root; screenName: root.key; busy: root.busy; tvBig: root.tvBig }

    ShaderEffectSource { id: oldSrc; sourceItem: root.frontSlot; live: true; smooth: true; visible: false }
    ShaderEffectSource { id: newSrc; sourceItem: root.backSlot; live: true; smooth: true; visible: false }

    ShaderEffect {
        anchors.fill: parent
        visible: root.running && !root.outlineMode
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

    // Outline-first mode: draw the character contour, fill it, then spread the
    // wallpaper outwards from it. The cached maps come from BiRefNet masks.
    ShaderEffect {
        anchors.fill: parent
        visible: root.running && root.outlineMode && root.mapsLoaded
        property var oldTex: oldSrc
        property var newTex: newSrc
        property var fieldTex: fieldImg
        property var lineTex: lineImg
        property real t: root.prog
        property real mode: 1
        property real sw: width
        property real sh: height
        property real fw: Math.max(fieldImg.implicitWidth, 1)
        property real fh: Math.max(fieldImg.implicitHeight, 1)
        property real lw: Math.max(lineImg.implicitWidth, 1)
        property real lh: Math.max(lineImg.implicitHeight, 1)
        property real glow: 0
        property real lineW: 3
        property real sdRange: 16
        property real seed: root.seed
        // All desktop displays are 16:9; the helper crops maps to the same
        // centred cover-frame as the wallpaper images.
        property vector4d cropOld: Qt.vector4d(0, 0, 1, 1)
        property vector4d cropNew: Qt.vector4d(0, 0, 1, 1)
        property color ember: root.ember
        property color ink: Theme.text
        fragmentShader: Qt.resolvedUrl("../../shaders/outline.v4.frag.qsb")
    }

    // ---- picker live preview: crossfades over everything while you browse ----
    Image {
        id: prev
        anchors.fill: parent
        z: 50
        readonly property string want: Wall.previewFor(root.key)
        property string shown: ""
        onWantChanged: if (want) shown = want
        source: shown ? "file://" + shown : ""
        sourceSize: Qt.size(root.width / 2, root.height / 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        opacity: want && status === Image.Ready ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        onOpacityChanged: if (opacity === 0 && !want) shown = ""
    }
}
