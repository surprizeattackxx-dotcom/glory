import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

// Depth effects for the resting wallpaper of one output (not a transition):
// a big clock and falling snow / rain / dust BEHIND the character (using the
// cut-out map), a rim glow, a bass pulse, and a focus blur while windows are open.
Item {
    id: fx
    required property var wp                 // the Wallpaper stack
    required property string screenName
    property bool busy: false                // windows on this output's workspace
    property bool tvBig: false               // TV is showing the big now-playing screen
    anchors.fill: parent

    readonly property var desc: wp.frontSlot ? wp.frontSlot.desc : null
    readonly property bool isTv: Desk.isViewport(screenName)
    readonly property bool clockOn: !tvBig && (Config.s.depthClock === "all" || (Config.s.depthClock === "tv" && isTv))
    readonly property bool vizOn: !tvBig && Media.playing && (Config.s.wallViz === "all" || (Config.s.wallViz === "tv" && isTv))
    readonly property bool layerOn: clockOn || vizOn
    readonly property int partKind: {
        const a = Config.s.ambient
        if (a === "snow") return 1
        if (a === "rain") return 2
        if (a === "dust") return 3
        if (a !== "auto") return 0
        const c = Stats.code
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return 1
        if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82) || c >= 95) return 2
        return 3
    }
    readonly property bool hasMask: maskImg.status === Image.Ready && fieldPath !== "" && !(desc?.span ?? false)
    readonly property bool wanted: layerOn || partKind > 0 || (Config.s.rimGlow && hasMask) || Config.s.wallPulse
                                   || (Config.s.focusBlur && busy)
    visible: wanted && !wp.running && desc !== null && Motion.scale > 0

    // ---- the cut-out map of the wallpaper on show ----
    property string fieldPath: ""
    onDescChanged: lookup()
    Component.onCompleted: lookup()
    function lookup() {
        fieldPath = ""
        if (!desc || desc.kind !== "image" || desc.span || !Config.s.outline) return
        find.running = false
        find.command = [Wall.outlinePy, Quickshell.shellPath("scripts/poke-outline.py"), desc.path, "--cached"]
        find.running = true
    }
    Process {
        id: find
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(/\s+/)
                fx.fieldPath = p.length >= 2 && p[0].startsWith("/") ? p[0] : ""
            }
        }
    }
    Connections { target: Wall; function onGo() { if (!fx.hasMask) relook.restart() } }
    Timer { id: relook; interval: 2500; onTriggered: fx.lookup() }       // maps may have been cut just now
    Image { id: maskImg; visible: false; asynchronous: true; source: fx.fieldPath ? "file://" + fx.fieldPath : "" }

    // ---- animated inputs ----
    property real blurAmt: Config.s.focusBlur && busy ? 1 : 0
    Behavior on blurAmt { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
    property real pulse: 0
    Connections {
        target: Wave
        function onKick(k) { if (Config.s.wallPulse && fx.visible) { pulseAnim.stop(); fx.pulse = Math.min(1, k); pulseAnim.start() } }
    }
    NumberAnimation { id: pulseAnim; target: fx; property: "pulse"; to: 0; duration: 520; easing.type: Easing.OutCubic }

    // ---- clock layer (rendered into a texture, drawn behind the character) ----
    SystemClock { id: clk; precision: SystemClock.Minutes }
    Item {
        id: clockLayer
        anchors.fill: parent
        // music bars along the bottom, mirrored from the centre (bass in the middle),
        // 12 bands interpolated to 2 x 36 bars (idea: caelestia background Visualiser)
        Row {
            id: viz
            visible: fx.vizOn
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.0 }
            readonly property int half: 36
            readonly property real bw: fx.width * 0.86 / (half * 2)
            spacing: 0
            Repeater {
                model: viz.half * 2
                delegate: Item {
                    required property int index
                    width: viz.bw; height: fx.height * 0.3
                    // distance from the centre → band position 0..11
                    readonly property real pos: Math.abs(index - (viz.half - 0.5)) / viz.half * (Wave.bars - 1)
                    readonly property real lv: {
                        const L = Wave.levels, i = Math.floor(pos), f = pos - i
                        const a = L[Math.min(i, Wave.bars - 1)] ?? 0, b = L[Math.min(i + 1, Wave.bars - 1)] ?? 0
                        return a + (b - a) * f
                    }
                    Rectangle {
                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                        width: parent.width * 0.62; radius: width / 2
                        height: Math.max(width, parent.height * parent.lv)
                        Behavior on height { NumberAnimation { duration: 70 } }
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.95) }
                            GradientStop { position: 1; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.05) }
                        }
                    }
                }
            }
        }
        Column {
            visible: fx.clockOn
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.065
            spacing: -parent.height * 0.02
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(clk.date, "dddd, MMMM d")
                color: Qt.rgba(1, 1, 1, 0.9)
                font { family: "Inter Display"; weight: Font.DemiBold; pixelSize: fx.height * 0.034; letterSpacing: fx.height * 0.002 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(clk.date, Config.s.clock24 ? "HH:mm" : "h:mm")
                color: Qt.rgba(Theme.primary.r * 0.25 + 0.75, Theme.primary.g * 0.25 + 0.75, Theme.primary.b * 0.25 + 0.75, 0.96)
                font { family: "Inter Display"; weight: Font.Black; pixelSize: fx.height * 0.27; letterSpacing: -fx.height * 0.006 }
            }
        }
    }
    ShaderEffectSource { id: clockSrc; sourceItem: clockLayer; hideSource: true; live: true; visible: false }
    ShaderEffectSource { id: wallSrc; sourceItem: fx.visible ? fx.wp.frontSlot : null; hideSource: fx.visible; live: true; mipmap: true; smooth: true; visible: false }

    ShaderEffect {
        anchors.fill: parent
        property var wall: wallSrc
        property var field: maskImg
        property var clockTex: clockSrc
        property vector4d dims: Qt.vector4d(width, height, fx.wp.t, fx.hasMask ? 1 : 0)
        property vector4d fxv: Qt.vector4d(fx.blurAmt * 0.85, fx.blurAmt, fx.pulse, Config.s.rimGlow ? 1 : 0)
        property vector4d parts: Qt.vector4d(fx.partKind, fx.partKind === 3 ? 0.35 : 0.55, 0.35, fx.layerOn ? 1 : 0)
        property vector4d glowCol: Qt.vector4d(Theme.primary.r, Theme.primary.g, Theme.primary.b, 1)
        fragmentShader: Qt.resolvedUrl("../../shaders/depth.v1.frag.qsb")
    }
}
