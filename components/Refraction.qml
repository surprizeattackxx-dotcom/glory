import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// Real refraction for a glass shape (after sudarshanmg/liquid-glass components/Refraction.qml, MIT).
// Fill the shape with it. source "wallpaper": bends this screen's wallpaper (the pill at rest,
// whose strip windows never cover). source "screen": a live capture, rim-only, only while visible
// (open panels floating over windows).
Item {
    id: root
    required property Item target
    required property var screen
    property string source: "wallpaper"
    property real radius: Theme.px(22)
    property real strength: 1
    property real windowX: 0
    property real windowY: 0
    property var follow: null
    anchors.fill: parent

    readonly property bool live: source === "screen"
    readonly property bool wanted: strength > 0.01 && target.visible && target.opacity > 0.01 && !Desk.gameMode
    readonly property size screenSize: Qt.size(screen ? screen.width : 3840, screen ? screen.height : 2160)
    readonly property var desc: screen ? Wall.descFor(screen.name) : null
    visible: wanted && (live ? capture.hasContent : wall.status === Image.Ready)

    // the wallpaper at half size: plenty for bent glass, a quarter of the memory
    Image {
        id: wall
        visible: false
        width: root.screenSize.width; height: root.screenSize.height
        source: !root.live && root.wanted && root.desc?.kind === "image" ? "file://" + root.desc.path : ""
        sourceSize: Qt.size(root.screenSize.width / 2, root.screenSize.height / 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }
    ScreencopyView {
        id: capture
        visible: false
        width: root.screenSize.width; height: root.screenSize.height
        captureSource: root.live && root.wanted ? root.screen : null
        live: root.live && root.wanted
    }
    ShaderEffectSource { id: captureTex; visible: false; sourceItem: root.live ? capture : null; live: true; hideSource: true }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/refract.v1.frag.qsb")
        property variant src: root.live ? captureTex : wall
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d itemPos: {
            void root.target.x; void root.target.y; void root.target.width; void root.target.height
            void root.windowX; void root.windowY; void root.follow
            const p = root.target.mapToItem(null, 0, 0)
            return Qt.vector2d(p.x + root.windowX, p.y + root.windowY)
        }
        property vector2d screenSize: Qt.vector2d(root.screenSize.width, root.screenSize.height)
        property real radius: root.radius
        property real rim: Math.min(Theme.px(16), Math.min(width, height) * 0.4)
        property real strength: root.strength
        property real rimOnly: root.live ? 1 : 0
    }
}
