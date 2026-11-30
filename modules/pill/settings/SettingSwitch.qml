import QtQuick
import qs.core

MouseArea {
    id: sw
    property bool on: false
    signal toggled()
    width: Theme.px(40); height: Theme.px(22)
    cursorShape: Qt.PointingHandCursor
    onClicked: toggled()

    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: sw.on ? Theme.primary : Qt.rgba(1, 1, 1, 0.12)
        Behavior on color { ColorAnimation { duration: 160 } }
        Rectangle {
            width: parent.height - Theme.px(6); height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: sw.on ? parent.width - width - Theme.px(3) : Theme.px(3)
            color: sw.on ? Theme.pitch : Theme.pillText
            Behavior on x { SpringAnimation { spring: 5; damping: 0.32 } }
        }
    }
}
