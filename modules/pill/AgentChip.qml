import QtQuick
import qs.core
import qs.components
import qs.services

// Coding agents beside the clock: a dot that pulses while they work, turns amber when one needs you, and counts them.
MouseArea {
    id: chip
    readonly property color tone: Agents.top === "waiting" ? Theme.warn : Agents.top === "working" ? Theme.primary : Theme.ok
    readonly property int n: Agents.items.length || Approvals.queue.length
    width: row.implicitWidth + Theme.px(18)
    height: Theme.px(24)
    hoverEnabled: true

    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: Qt.rgba(chip.tone.r, chip.tone.g, chip.tone.b, chip.containsMouse ? 0.28 : 0.17)
        Behavior on color { ColorAnimation { duration: 250 } }
    }
    Row {
        id: row
        anchors.centerIn: parent; spacing: Theme.px(6)
        Rectangle {
            width: Theme.px(7); height: width; radius: width / 2; color: chip.tone; anchors.verticalCenter: parent.verticalCenter
            SequentialAnimation on opacity {
                running: Agents.top !== "done"; loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: Agents.top === "waiting" ? 420 : 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: Agents.top === "waiting" ? 420 : 900; easing.type: Easing.InOutSine }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Agents.top === "waiting" ? (Agents.waiting + " waiting") : Agents.top === "working" ? (Agents.working > 1 ? Agents.working + " working" : "working") : "done"
            color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.DemiBold }
        }
    }
}
