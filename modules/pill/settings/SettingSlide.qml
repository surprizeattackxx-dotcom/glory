import QtQuick
import qs.core

SettingRow {
    id: sl
    property string key: ""
    property real from: 0
    property real to: 1
    property real step: 0.1
    property var fmt: v => String(v)
    readonly property real value: Config.s[key] ?? from

    function set(x) {
        const raw = from + Math.max(0, Math.min(1, x)) * (to - from)
        Config.s[key] = Math.round(raw / step) * step
    }

    Row {
        spacing: Theme.px(10)
        Item {
            width: Theme.px(170); height: Theme.px(22)
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                height: Theme.px(5); radius: height / 2; color: Qt.rgba(1, 1, 1, 0.12)
                Rectangle {
                    height: parent.height; radius: height / 2; color: Theme.pillText
                    width: parent.width * (sl.value - sl.from) / (sl.to - sl.from)
                }
            }
            Rectangle {
                width: Theme.px(14); height: width; radius: width / 2; color: Theme.pillText
                anchors.verticalCenter: parent.verticalCenter
                x: (parent.width - width) * (sl.value - sl.from) / (sl.to - sl.from)
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onPressed: m => sl.set(m.x / width)
                onPositionChanged: m => { if (pressed) sl.set(m.x / width) }
            }
        }
        Text {
            width: Theme.px(52); horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
            text: sl.fmt(sl.value); color: Theme.pillDim
            font { family: Theme.fontMono; pixelSize: Theme.px(11); features: { "tnum": 1 } }
        }
    }
}
