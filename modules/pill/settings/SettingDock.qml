import QtQuick
import qs.core
import qs.components
import qs.services

// Editor for the control center's icon buttons: the current row with move / remove, and the buttons you can add.
Item {
    id: ed
    width: parent ? parent.width : 0
    height: col.implicitHeight + Theme.px(14)

    component Pill: MouseArea {
        property string glyph: ""
        property string text: ""
        property color tint: Theme.pillText
        width: row.implicitWidth + Theme.px(18); height: Theme.px(28); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.wash(parent.containsMouse ? 0.14 : 0.07) }
        Row { id: row; anchors.centerIn: parent; spacing: Theme.px(6)
            Glyph { text: parent.parent.glyph; size: Theme.px(11); color: parent.parent.tint; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: parent.parent.text !== ""; text: parent.parent.text; color: parent.parent.tint; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(10) } } }
    }

    Column {
        id: col
        x: Theme.px(10); y: Theme.px(6); width: parent.width - Theme.px(20); spacing: Theme.px(8)
        Text { text: "Control center buttons  (shown in this order)"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium } }
        Flow {
            width: parent.width; spacing: Theme.px(8)
            Repeater {
                model: CCDock.chosen
                delegate: Rectangle {
                    required property var modelData
                    width: inner.implicitWidth + Theme.px(14); height: Theme.px(32); radius: height / 2; color: Theme.wash(0.08)
                    Row { id: inner; anchors.centerIn: parent; spacing: Theme.px(4)
                        Glyph { text: modelData.g; size: Theme.px(12); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.l; color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                        MouseArea { width: Theme.px(20); height: Theme.px(24); cursorShape: Qt.PointingHandCursor; onClicked: CCDock.move(modelData.id, -1)
                            Glyph { anchors.centerIn: parent; text: "\uf053"; size: Theme.px(9); color: Theme.pillDim } }
                        MouseArea { width: Theme.px(20); height: Theme.px(24); cursorShape: Qt.PointingHandCursor; onClicked: CCDock.move(modelData.id, 1)
                            Glyph { anchors.centerIn: parent; text: "\uf054"; size: Theme.px(9); color: Theme.pillDim } }
                        MouseArea { width: Theme.px(20); height: Theme.px(24); cursorShape: Qt.PointingHandCursor; onClicked: CCDock.remove(modelData.id)
                            Glyph { anchors.centerIn: parent; text: "\uf00d"; size: Theme.px(9); color: Theme.error } }
                    }
                }
            }
        }
        Text { visible: CCDock.available.length > 0; text: "Add"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        Flow {
            width: parent.width; spacing: Theme.px(8)
            Repeater {
                model: CCDock.available
                delegate: Pill { required property var modelData; glyph: modelData.g; text: modelData.l; onClicked: CCDock.add(modelData.id) }
            }
        }
        Pill { glyph: "\uf2ea"; text: "Reset to default"; tint: Theme.pillDim; onClicked: CCDock.reset() }
    }
}
