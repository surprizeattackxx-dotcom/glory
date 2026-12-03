import QtQuick
import qs.core

Item {
    id: r
    property string label: ""
    property string hint: ""
    default property alias control: slot.data
    width: parent ? parent.width : 0
    height: Math.max(Theme.px(44), txt.implicitHeight + Theme.px(14), slot.height + Theme.px(12))

    Rectangle { anchors.fill: parent; radius: Theme.px(10); color: hov.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent" }
    HoverHandler { id: hov }
    // Settings search jumps here: a short accent flash so you can see which row it was
    function flash() { glow.opacity = 0.35; fade.restart() }
    Rectangle { id: glow; anchors.fill: parent; radius: Theme.px(10); color: Theme.primary; opacity: 0
        NumberAnimation on opacity { id: fade; running: false; to: 0; duration: 1400; easing.type: Easing.OutCubic } }

    Column {
        id: txt
        anchors { left: parent.left; leftMargin: Theme.px(10); right: slot.left; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
        Text {
            width: parent.width; text: r.label; color: Theme.pillText; elide: Text.ElideRight
            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium }
        }
        Text {
            width: parent.width; visible: r.hint !== ""; text: r.hint; color: Theme.pillDim; wrapMode: Text.WordWrap
            font { family: Theme.fontMono; pixelSize: Theme.px(10) }
        }
    }

    Item {
        id: slot
        anchors { right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
        width: childrenRect.width; height: childrenRect.height
    }
}
