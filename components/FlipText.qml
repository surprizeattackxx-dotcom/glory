import QtQuick

// Text whose characters roll when they change: the old one slides up and out,
// the new one rises in from below. Unchanged characters stay put.
// Idea: Panacea FlipText (MIT); reimplemented per character.
Row {
    id: ft
    property string text: ""
    property color color: "white"
    property font font
    property int duration: 320

    Repeater {
        model: ft.text.length
        delegate: Item {
            id: cell
            required property int index
            readonly property string ch: ft.text.charAt(index)
            property string shown: ch
            property string old: ""
            width: cur.implicitWidth
            height: cur.implicitHeight
            clip: true
            onChChanged: {
                if (ch === shown) return
                old = shown; shown = ch
                roll.restart()
            }
            Text { id: prev; text: cell.old; color: ft.color; font: ft.font; y: 0; visible: roll.running }
            Text { id: cur; text: cell.shown; color: ft.color; font: ft.font }
            ParallelAnimation {
                id: roll
                NumberAnimation { target: prev; property: "y"; from: 0; to: -cell.height; duration: ft.duration; easing.type: Easing.InCubic }
                NumberAnimation { target: prev; property: "opacity"; from: 1; to: 0; duration: ft.duration }
                NumberAnimation { target: cur; property: "y"; from: cell.height; to: 0; duration: ft.duration; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                NumberAnimation { target: cur; property: "opacity"; from: 0; to: 1; duration: ft.duration }
            }
        }
    }
}
