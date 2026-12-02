import QtQuick
import qs.core
import qs.components
import qs.services

// Recording chip: a pulsing red dot and the running time. Click to stop.
MouseArea {
    id: chip
    readonly property color red: "#ff5f6d"
    width: row.implicitWidth + Theme.px(16)
    height: Theme.px(24)
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true
    onClicked: Rec.stop()

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(chip.red.r, chip.red.g, chip.red.b, chip.containsMouse ? 0.30 : 0.18)
        Behavior on color { ColorAnimation { duration: 200 } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.px(7)
        Rectangle {
            id: dot
            width: Theme.px(8); height: width; radius: width / 2; color: chip.red
            anchors.verticalCenter: parent.verticalCenter
            SequentialAnimation on opacity {
                running: Rec.state === "recording"; loops: Animation.Infinite
                NumberAnimation { to: 0.3; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Rec.state === "selecting" ? "Select area" : Rec.state === "finishing" ? "Saving…" : chip.containsMouse ? "Stop" : Rec.clock(Rec.secs)
            color: Theme.pillText
            font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold }
        }
    }
}
