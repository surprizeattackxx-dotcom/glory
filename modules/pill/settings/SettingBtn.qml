import QtQuick
import qs.core

MouseArea {
    id: b
    property string label: ""
    property color tint: Theme.pillText
    width: t.implicitWidth + Theme.px(22); height: Theme.px(28)
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, b.containsMouse ? 0.13 : 0.07) }
    Text {
        id: t; anchors.centerIn: parent; text: b.label; color: b.tint
        font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium }
    }
}
