import QtQuick
import qs.core
import qs.components
import qs.services

// Hover peek (idea: sudarshanmg/liquid-glass capsule peek): hovering the centre pill grows it
// into a scrolling marquee of live stats. Click still opens the control center.
Item {
    id: root
    implicitWidth: Theme.px(470)
    implicitHeight: Theme.px(38)
    property bool running: false
    clip: true

    readonly property string line: [
        "CPU " + Math.round(Stats.cpu * 100) + "%  " + Math.round(Stats.cpuTemp) + "°",
        "GPU " + Math.round(Stats.gpu * 100) + "%  " + Math.round(Stats.gpuTemp) + "°",
        "VRAM " + (Stats.vramUsed / 1024).toFixed(1) + "/" + (Stats.vramTotal / 1024).toFixed(0) + "G",
        "RAM " + Stats.ramUsedGb.toFixed(1) + "/" + Stats.ramTotalGb.toFixed(0) + "G",
        "↓ " + Stats.fmtRate(Stats.down) + "  ↑ " + Stats.fmtRate(Stats.up),
        Stats.hasWeather ? Math.round(Stats.tempF) + Stats.unit + " " + (Stats.place || "") : ""
    ].filter(s => s).join("   ·   ") + "   ·   "

    // fade the ends
    Item {
        id: strip
        anchors.fill: parent
        anchors.leftMargin: Theme.px(16); anchors.rightMargin: Theme.px(16)
        clip: true
        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: 2
                Text {
                    id: t
                    text: root.line
                    color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(12); features: { "tnum": 1 } }
                }
            }
            NumberAnimation on x {
                running: root.running && Motion.scale > 0
                from: 0; to: -row.width / 2
                duration: Math.max(4000, row.width / 2 / Theme.px(60) * 1000)
                loops: Animation.Infinite
            }
        }
    }
    Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom } width: Theme.px(26)
        gradient: Gradient { orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.pitch } GradientStop { position: 1; color: "transparent" } } }
    Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: Theme.px(26)
        gradient: Gradient { orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Theme.pitch } } }
}
