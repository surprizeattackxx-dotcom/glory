import QtQuick
import qs.core

// A pill group inside the bar: a soft rounded backdrop around a row of items.
Rectangle {
    id: root
    default property alias content: row.data
    property alias spacing: row.spacing
    property real pad: Theme.px(12)
    property bool hot: false
    implicitWidth: row.implicitWidth + pad * 2
    implicitHeight: Theme.px(34)
    radius: height / 2
    color: hot ? Theme.pillHi : Theme.pill
    Behavior on color { ColorAnimation { duration: Motion.hover } }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.px(8)
    }
}
