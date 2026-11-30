import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import qs.core
import qs.components
import qs.services

// The island: a pill at the top edge that morphs between a clock, a mini player and a full player.
// One spring-driven `p` (0 idle → 1 mini → 2 full) derives width, height, radius and content opacity,
// so nothing can fall out of sync mid-morph.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    readonly property real topGap: Theme.px(10) + (Desk.roleOf(modelData.name) === "viewport" ? 0 : Desk.topInset)

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.px(230) + topGap
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-island"
    mask: Region { item: pill }

    property bool pinned: false                      // click to pin the full player open
    readonly property int target: !Media.active ? 0 : (pinned || hover.hovered) ? 2 : 1
    property real p: target
    Behavior on p { SpringAnimation { spring: Motion.islandSpring.spring; damping: Motion.islandSpring.damping; epsilon: 0.001 } }

    function lerp3(a, b, c) { return p <= 1 ? a + (b - a) * Math.max(0, p) : b + (c - b) * Math.min(1, p - 1) }

    Glass {
        id: pill
        anchors { top: parent.top; topMargin: win.topGap; horizontalCenter: parent.horizontalCenter }
        width: win.lerp3(Theme.px(170), Theme.px(380), Theme.px(620))
        height: win.lerp3(Theme.px(44), Theme.px(66), Theme.px(176))
        radius: Math.min(height / 2, win.lerp3(height / 2, Theme.px(33), Theme.px(34)))
        fill: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.78)

        HoverHandler { id: hover }
        TapHandler { onTapped: win.pinned = !win.pinned }

        // ---- idle: clock ----
        SystemClock { id: clk; precision: SystemClock.Minutes }
        Text {
            anchors.centerIn: parent
            opacity: Math.max(0, 1 - win.p * 2.2)
            visible: opacity > 0.01
            text: Qt.formatTime(clk.date, "HH:mm") + "  ·  " + Qt.formatDate(clk.date, "ddd d")
            color: Theme.text
            font { family: Theme.fontDisplay; pixelSize: Theme.px(17); weight: Font.DemiBold }
        }

        // ---- mini + full: art, titles, transport ----
        Item {
            id: player
            anchors.fill: parent
            anchors.margins: Theme.px(11)
            opacity: Math.max(0, Math.min(1, win.p - 0.5))
            visible: opacity > 0.01

            ClippingRectangle {
                id: art
                readonly property real s: win.lerp3(0, Theme.px(44), Theme.px(112))
                width: s; height: s
                radius: win.p > 1 ? Theme.px(18) : s / 2
                color: Theme.card
                Image {
                    anchors.fill: parent
                    source: Media.art
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(256, 256)
                }
                Glyph { anchors.centerIn: parent; text: "\uf001"; visible: Media.art === ""; color: Theme.textFaint }
                // slow rotation while playing, only at disc size
                rotation: 0
                RotationAnimation on rotation { running: Media.playing && win.p < 1.2; from: 0; to: 360; duration: 14000; loops: Animation.Infinite }
                Binding { target: art; property: "rotation"; value: 0; when: win.p >= 1.2 }
            }

            Column {
                id: titles
                anchors { left: art.right; leftMargin: Theme.px(14); right: mini.left; rightMargin: Theme.px(10) }
                y: win.p > 1.2 ? Theme.px(6) : (parent.height - height) / 2
                spacing: Theme.px(2)
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: Media.title
                    color: Theme.text
                    font { family: Theme.fontDisplay; pixelSize: win.lerp3(Theme.px(15), Theme.px(16), Theme.px(22)); weight: Font.DemiBold }
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: Media.artist
                    color: Theme.textDim
                    font { family: Theme.fontText; pixelSize: win.lerp3(Theme.px(12), Theme.px(13), Theme.px(15)) }
                }
            }

            // mini: bars that follow the real output level
            Row {
                id: mini
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: win.p > 1.2 ? -Theme.px(36) : 0 }
                spacing: Theme.px(4)
                opacity: Media.playing ? 1 : 0.35
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        width: Theme.px(4); radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.primary
                        property real wob: 0.5 + 0.5 * Math.sin(Scene.time * (2.2 + index * 0.7) + index)
                        height: Theme.px(5) + (Theme.px(24)) * Math.min(1, level.peak * 2.4 * (0.45 + 0.55 * wob)) * (Media.playing ? 1 : 0.15)
                        Behavior on height { NumberAnimation { duration: 80 } }
                    }
                }
            }
            PwNodePeakMonitor { id: level; node: Audio.sink; enabled: Media.playing }

            // full: transport + progress
            Row {
                id: transport
                opacity: Math.max(0, Math.min(1, win.p - 1.4) / 0.6)
                visible: opacity > 0.01
                anchors { left: art.right; leftMargin: Theme.px(14); bottom: parent.bottom; bottomMargin: Theme.px(22) }
                spacing: Theme.px(26)
                Hoverable { width: Theme.px(36); height: Theme.px(36); onClicked: Media.previous(); Glyph { anchors.centerIn: parent; text: "\uf048"; size: Theme.px(18) } }
                Hoverable { width: Theme.px(44); height: Theme.px(36); onClicked: Media.toggle(); Glyph { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; size: Theme.px(24); color: Theme.primary } }
                Hoverable { width: Theme.px(36); height: Theme.px(36); onClicked: Media.next(); Glyph { anchors.centerIn: parent; text: "\uf051"; size: Theme.px(18) } }
            }
            Rectangle {
                id: bar
                opacity: transport.opacity
                visible: opacity > 0.01
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Theme.px(4); radius: height / 2
                color: Theme.hairline
                Rectangle {
                    height: parent.height; radius: height / 2; color: Theme.primary
                    width: Media.length > 0 ? parent.width * Math.min(1, Media.position / Media.length) : 0
                }
            }
        }
    }
}
