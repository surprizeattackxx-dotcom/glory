import QtQuick
import QtQuick.Shapes
import qs.core
import qs.components
import qs.services

// A live activity (timer / stopwatch) as a small capsule on the pill:
// ring + time, a drain line along the bottom and a light sweep; amber in the last minute.
// left click: pause / resume · right click: cancel
MouseArea {
    id: chip
    required property var item
    readonly property bool urgent: Timers.urgent(item)
    readonly property color tint: urgent ? Theme.warn : Theme.primary
    width: row.implicitWidth + Theme.px(16)
    height: Theme.px(24)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true
    onClicked: m => m.button === Qt.RightButton ? Timers.cancel(item.id) : Timers.toggle(item.id)

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(chip.tint.r, chip.tint.g, chip.tint.b, chip.containsMouse ? 0.26 : 0.16)
        clip: true
        Behavior on color { ColorAnimation { duration: 300 } }

        // drain line
        Rectangle {
            visible: chip.item.kind === "timer"
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: parent.radius * 0.6 }
            height: Theme.px(2); radius: 1
            width: (parent.width - parent.radius * 1.2) * Timers.frac(chip.item)
            color: chip.tint
            opacity: 0.8
        }
        // sweep of light
        Rectangle {
            id: sweep
            visible: !chip.item.paused
            width: parent.width * 0.45; height: parent.height
            opacity: chip.urgent ? 0.30 : 0.16
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: "white" }
                GradientStop { position: 1; color: "transparent" }
            }
            NumberAnimation on x {
                running: sweep.visible
                from: -sweep.width; to: bg.width
                duration: chip.urgent ? 1100 : 2600
                loops: Animation.Infinite
                easing.type: Easing.InOutSine
            }
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.px(6)
        Item {
            id: ring
            width: Theme.px(Config.s.wavy ? 15 : 13); height: width
            anchors.verticalCenter: parent.verticalCenter
            WavyProgress {
                anchors.fill: parent
                visible: Config.s.wavy
                progress: Timers.frac(chip.item)
                stroke: Theme.px(1.8); amp: Theme.px(0.9); waves: 6
                moving: !chip.item.paused
                fill: chip.tint
            }
            Shape {
                visible: !Config.s.wavy
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Qt.rgba(1, 1, 1, 0.16); strokeWidth: Theme.px(1.8); fillColor: "transparent"
                    PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                }
                ShapePath {
                    strokeColor: chip.tint; strokeWidth: Theme.px(1.8); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1); radiusY: radiusX
                        startAngle: -90; sweepAngle: 360 * Timers.frac(chip.item) }
                }
            }
            Glyph {
                anchors.centerIn: parent
                visible: chip.item.paused
                text: "\uf04c"; size: Theme.px(6); color: chip.tint
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Timers.text(chip.item)
            color: chip.item.paused ? Theme.pillDim : Theme.pillText
            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.DemiBold; features: { "tnum": 1 } }
        }
    }

    SequentialAnimation on scale {
        running: chip.urgent
        loops: Animation.Infinite
        NumberAnimation { to: 1.05; duration: 500; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 500; easing.type: Easing.InOutSine }
        onStopped: chip.scale = 1
    }
}
