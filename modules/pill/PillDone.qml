import QtQuick
import qs.core
import qs.components
import qs.services

// "Done" flash: a timer ran out. Pulses until clicked (or 8 s).
MouseArea {
    id: root
    implicitWidth: Theme.px(300)
    implicitHeight: Theme.px(50)
    cursorShape: Qt.PointingHandCursor
    onClicked: Island.dismissFlash()
    readonly property var d: Island.flashData

    Rectangle {      // pulsing glow ring
        anchors.fill: parent
        anchors.margins: Theme.px(2)
        radius: height / 2
        color: "transparent"
        border.width: Theme.px(2)
        border.color: Theme.warn
        SequentialAnimation on opacity {
            running: root.visible
            loops: Animation.Infinite
            NumberAnimation { from: 0.15; to: 0.9; duration: 520; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.9; to: 0.15; duration: 520; easing.type: Easing.InOutSine }
        }
    }
    Row {
        anchors { left: parent.left; leftMargin: Theme.px(18); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(12)
        Rectangle {
            width: Theme.px(30); height: width; radius: width / 2
            color: Qt.rgba(Theme.warn.r, Theme.warn.g, Theme.warn.b, 0.2)
            anchors.verticalCenter: parent.verticalCenter
            Glyph { anchors.centerIn: parent; text: root.d.glyph; size: Theme.px(13); color: Theme.warn
                SequentialAnimation on rotation {
                    running: root.visible; loops: Animation.Infinite
                    NumberAnimation { to: 14; duration: 90 } NumberAnimation { to: -14; duration: 180 } NumberAnimation { to: 0; duration: 90 }
                    PauseAnimation { duration: 700 }
                }
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text { text: root.d.title; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
            Text { text: root.d.sub; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }
    }
    Text {
        anchors { right: parent.right; rightMargin: Theme.px(20); verticalCenter: parent.verticalCenter }
        text: "dismiss"; color: Theme.pillDim
        font { family: Theme.fontMono; pixelSize: Theme.px(10) }
    }
}
