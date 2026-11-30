import QtQuick
import qs.core
import qs.components
import qs.services

// In-pill OSD: glyph · label · level bar · percent (volume / mic).
Item {
    id: root
    implicitWidth: Theme.px(280)
    implicitHeight: Theme.px(38)
    readonly property var d: Island.osd

    Row {
        anchors { fill: parent; leftMargin: Theme.px(16); rightMargin: Theme.px(16) }
        spacing: Theme.px(12)
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: root.d.glyph; size: Theme.px(13)
            color: root.d.label === "Muted" || root.d.label === "Mic off" ? Theme.error : Theme.primary
            width: Theme.px(16)
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.d.label; color: Theme.pillText
            width: root.d.value >= 0 ? Theme.px(56) : implicitWidth
            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium }
        }
        Rectangle {
            visible: root.d.value >= 0
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - Theme.px(16) - Theme.px(56) - Theme.px(40) - parent.spacing * 3
            height: Theme.px(5); radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.12)
            Rectangle {
                height: parent.height; radius: height / 2
                width: parent.width * Math.max(0, Math.min(1, root.d.value))
                color: Theme.pillText
                Behavior on width { NumberAnimation { duration: 90 } }
            }
        }
        Text {
            visible: root.d.value >= 0
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.px(40); horizontalAlignment: Text.AlignRight
            text: Math.round(root.d.value * 100) + "%"; color: Theme.pillDim
            font { family: Theme.fontMono; pixelSize: Theme.px(11); features: { "tnum": 1 } }
        }
    }
}
