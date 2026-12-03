import QtQuick
import qs.core

// Visual card container that groups related SettingRow items under a section header.
Column {
    id: grp
    property string title: ""
    default property alias content: inner.data
    width: parent ? parent.width : 0
    spacing: Theme.px(6)
    topPadding: Theme.px(6)
    bottomPadding: Theme.px(4)

    Text {
        visible: grp.title !== ""
        text: grp.title.toUpperCase()
        color: Theme.primary
        leftPadding: Theme.px(4)
        font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1.8) }
    }

    Rectangle {
        width: grp.width
        height: inner.implicitHeight + Theme.px(8)
        radius: Theme.px(12)
        color: Theme.pitchCard
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)

        Column {
            id: inner
            x: Theme.px(4); y: Theme.px(4)
            width: parent.width - Theme.px(8)
            spacing: Theme.px(1)
        }
    }
}
