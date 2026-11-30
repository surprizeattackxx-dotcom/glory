import QtQuick
import qs.core

// Animated weather picture for the stats card: sun with turning rays, moon,
// drifting clouds, falling rain or snow, a flash for thunder. Pure QML.
// Idea: serpantinum's parametric weather illustrations; reimplemented.
Item {
    id: art
    property int code: -1
    property bool day: true
    readonly property bool clear: code === 0 || code === 1
    readonly property bool cloudy: code >= 2
    readonly property bool rain: (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95
    readonly property bool snow: (code >= 71 && code <= 77) || code === 85 || code === 86
    readonly property bool thunder: code >= 95
    readonly property bool fog: code === 45 || code === 48
    implicitWidth: Theme.px(64)
    implicitHeight: Theme.px(52)
    clip: true

    // sun / moon
    Item {
        id: orb
        visible: art.code <= 3
        width: Theme.px(26); height: width
        x: art.cloudy ? Theme.px(6) : (art.width - width) / 2
        y: art.cloudy ? Theme.px(4) : (art.height - height) / 2
        Item {
            anchors.fill: parent
            visible: art.day
            RotationAnimation on rotation { from: 0; to: 360; duration: 14000; loops: Animation.Infinite; running: art.visible && Motion.scale > 0 }
            Repeater {
                model: 8
                delegate: Rectangle {
                    required property int index
                    width: Theme.px(2.4); height: Theme.px(6); radius: 1
                    color: "#ffcc4d"
                    x: orb.width / 2 - width / 2
                    y: -Theme.px(4)
                    transform: Rotation { origin.x: Theme.px(1.2); origin.y: orb.height / 2 + Theme.px(4); angle: index * 45 }
                }
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.62; height: width; radius: width / 2
            color: art.day ? "#ffcc4d" : "#e8e4d8"
            Rectangle {      // crescent bite
                visible: !art.day
                width: parent.width * 0.8; height: width; radius: width / 2
                x: parent.width * 0.35; y: -parent.height * 0.12
                color: Theme.pitch
            }
        }
    }

    // clouds
    component Cloud: Item {
        property color tone: "#cfd6df"
        width: Theme.px(34); height: Theme.px(18)
        Rectangle { x: 0; y: parent.height * 0.4; width: parent.width; height: parent.height * 0.6; radius: height / 2; color: parent.tone }
        Rectangle { x: parent.width * 0.18; y: parent.height * 0.1; width: parent.height * 0.8; height: width; radius: width / 2; color: parent.tone }
        Rectangle { x: parent.width * 0.42; y: 0; width: parent.height; height: width; radius: width / 2; color: parent.tone }
    }
    Cloud {
        id: c1
        visible: art.cloudy || art.fog
        tone: art.rain || art.thunder ? "#8c95a3" : "#cfd6df"
        y: Theme.px(12)
        SequentialAnimation on x {
            loops: Animation.Infinite; running: c1.visible && Motion.scale > 0
            NumberAnimation { from: Theme.px(14); to: Theme.px(22); duration: 3200; easing.type: Easing.InOutSine }
            NumberAnimation { from: Theme.px(22); to: Theme.px(14); duration: 3200; easing.type: Easing.InOutSine }
        }
    }
    Cloud {
        visible: art.code === 3 || art.rain || art.snow || art.fog
        tone: art.rain || art.thunder ? "#6f7885" : "#aeb6c2"
        scale: 0.75; x: Theme.px(2); y: Theme.px(6); opacity: 0.85
    }

    // rain / snow
    Repeater {
        model: art.rain || art.snow ? 7 : 0
        delegate: Rectangle {
            id: drop
            required property int index
            width: art.snow ? Theme.px(3.5) : Theme.px(1.6)
            height: art.snow ? width : Theme.px(6)
            radius: art.snow ? width / 2 : 1
            color: art.snow ? "white" : "#7fb6ff"
            x: Theme.px(16) + index * Theme.px(5)
            NumberAnimation on y {
                loops: Animation.Infinite; running: Motion.scale > 0
                from: Theme.px(26) - (drop.index % 3) * Theme.px(5); to: art.height
                duration: (art.snow ? 2200 : 700) + drop.index * 90
            }
        }
    }

    // thunder flash
    Text {
        visible: art.thunder
        text: "\uf0e7"; font.family: Theme.fontMono; font.pixelSize: Theme.px(14); color: "#ffd23f"
        x: Theme.px(28); y: Theme.px(26)
        SequentialAnimation on opacity {
            loops: Animation.Infinite; running: art.thunder
            NumberAnimation { to: 1; duration: 60 } NumberAnimation { to: 0; duration: 160 }
            NumberAnimation { to: 1; duration: 60 } NumberAnimation { to: 0; duration: 220 }
            PauseAnimation { duration: 2600 }
        }
    }

    // fog bars
    Repeater {
        model: art.fog ? 3 : 0
        delegate: Rectangle {
            required property int index
            x: Theme.px(8) + (index % 2) * Theme.px(6); y: Theme.px(32) + index * Theme.px(6)
            width: Theme.px(44); height: Theme.px(3); radius: 2; color: "#aeb6c2"; opacity: 0.7
        }
    }
}
