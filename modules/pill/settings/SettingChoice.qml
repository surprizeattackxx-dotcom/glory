import QtQuick
import qs.core

SettingRow {
    id: ch
    property string key: ""
    property var options: []          // [{ v, t }]

    Flow {
        id: fl
        width: Math.max(Theme.px(220), Math.min(Math.round(ch.width * 0.64), ch.options.length * Theme.px(88)))
        spacing: Theme.px(4)
        layoutDirection: Qt.RightToLeft
        Repeater {
            model: ch.options
            delegate: MouseArea {
                id: opt
                required property var modelData
                readonly property bool on: Config.s[ch.key] === modelData.v
                width: lbl.implicitWidth + Theme.px(18); height: Theme.px(26)
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: Config.s[ch.key] = modelData.v

                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    color: opt.on ? Theme.pillText : Qt.rgba(1, 1, 1, opt.containsMouse ? 0.12 : 0.07)
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
                Text {
                    id: lbl; anchors.centerIn: parent; text: opt.modelData.t
                    color: opt.on ? Theme.pitch : Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: opt.on ? Font.Bold : Font.Normal }
                }
            }
        }
    }
}
