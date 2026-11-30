//@ pragma Env QS_NO_RELOAD_POPUP=1
// Outline transition lab: renders shaders/outline.frag at fixed t values on the
// virtual WAYLAND-1 output and saves each frame, so the sequence can be
// inspected without touching the real desktop.
//   OUTLAB_OLD, OUTLAB_NEW, OUTLAB_FIELD, OUTLAB_LINE, OUTLAB_OUT (dir)
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

ShellRoot {
    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === (Quickshell.env("OUTLAB_SCREEN") || "WAYLAND-1")) ?? Quickshell.screens[0]
        anchors { top: true; left: true }
        implicitWidth: 1280; implicitHeight: 720
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "glory-outline-lab"
        color: "black"

        readonly property string out: Quickshell.env("OUTLAB_OUT")
        readonly property var steps: [0.0, 0.08, 0.16, 0.24, 0.32, 0.40, 0.48, 0.56, 0.64, 0.72, 0.84, 1.0]
        property int idx: 0

        Image { id: oldImg; anchors.fill: parent; fillMode: Image.PreserveAspectCrop
            source: "file://" + Quickshell.env("OUTLAB_OLD"); sourceSize: Qt.size(1280, 720) }
        Image { id: newImg; anchors.fill: parent; fillMode: Image.PreserveAspectCrop
            source: "file://" + Quickshell.env("OUTLAB_NEW"); sourceSize: Qt.size(1280, 720) }
        Image { id: fieldImg; visible: false; source: "file://" + Quickshell.env("OUTLAB_FIELD") }
        Image { id: lineImg; visible: false; source: "file://" + Quickshell.env("OUTLAB_LINE") }
        ShaderEffectSource { id: oldSrc; sourceItem: oldImg; hideSource: true }
        ShaderEffectSource { id: newSrc; sourceItem: newImg; hideSource: true }

        ShaderEffect {
            id: fx
            anchors.fill: parent
            property var oldTex: oldSrc
            property var newTex: newSrc
            property var fieldTex: fieldImg
            property var lineTex: lineImg
            property real t: win.steps[win.idx]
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
            property real seed: 1
            property vector4d cropOld: Qt.vector4d(0, 0, 1, 1)
            property vector4d cropNew: Qt.vector4d(0, 0, 1, 1)
            property color ember: "orange"
            property color ink: "white"
            fragmentShader: Quickshell.env("OUTLAB_SHADER") ? "file://" + Quickshell.env("OUTLAB_SHADER") : "file://" + Quickshell.env("OUTLAB_ROOT") + "/shaders/outline.v4.frag.qsb"
        }

        readonly property bool loaded: [oldImg, newImg, fieldImg, lineImg].every(i => i.status === Image.Ready)
        IpcHandler {
            target: "outlab"
            function ready(): bool { return win.loaded }
            function step(i: int): real { win.idx = i; return win.steps[i] }
            function count(): int { return win.steps.length }
            function quit(): void { Qt.quit() }
        }
    }
}
