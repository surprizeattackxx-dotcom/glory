import QtQuick
import qs.core
import qs.components

// Compact glyph + mono label chip used across the pill islands.
Row {
    property alias glyph: g.text
    property alias label: t.text
    property color tint: Theme.pillText
    property color textTint: Theme.pillText
    spacing: Theme.px(6)
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    Glyph { id: g; size: Theme.px(12); color: parent.tint; anchors.verticalCenter: parent.verticalCenter }
    Text { id: t; color: parent.textTint; font { family: Theme.fontMono; pixelSize: Theme.px(12) }
        anchors.verticalCenter: parent.verticalCenter }
}
