import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// The shelf: files you dropped on the pill. Drag one back out into any app,
// click to open, × to remove.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(560)
    implicitHeight: col.implicitHeight + Theme.px(32)
    onActiveChanged: if (active) forceActiveFocus()
    Keys.onEscapePressed: done()

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(12)
        Item {
            width: parent.width; height: Theme.px(22)
            Text { text: "Shelf"; color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } }
            Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: Shelf.items.length ? "clear" : "drop files on the pill"
                color: cl.containsMouse ? Theme.error : Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                MouseArea { id: cl; anchors.fill: parent; hoverEnabled: true; enabled: Shelf.items.length > 0
                    cursorShape: Qt.PointingHandCursor; onClicked: Shelf.clear() }
            }
        }
        Flow {
            width: parent.width
            spacing: Theme.px(10)
            Repeater {
                model: Shelf.items
                delegate: Item {
                    id: f
                    required property var modelData
                    width: Theme.px(96); height: Theme.px(112)
                    HoverHandler { id: fh }
                    Rectangle {
                        id: tile
                        width: parent.width; height: Theme.px(84); radius: Theme.px(12)
                        color: fh.hovered ? Qt.rgba(1, 1, 1, 0.10) : Theme.pitchCard
                        Drag.active: dragArea.drag.active
                        Drag.dragType: Drag.Automatic
                        Drag.supportedActions: Qt.CopyAction
                        Drag.mimeData: ({ "text/uri-list": "file://" + encodeURI(f.modelData.path) + "\r\n" })
                        Drag.imageSource: f.modelData.image ? "file://" + f.modelData.path : ""
                        ClippingRectangle {
                            anchors { fill: parent; margins: Theme.px(6) }
                            radius: Theme.px(8); color: "transparent"
                            visible: f.modelData.image
                            Image { anchors.fill: parent; source: f.modelData.image ? "file://" + f.modelData.path : ""
                                fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(192, 192) }
                        }
                        IconImage {
                            anchors.centerIn: parent
                            visible: !f.modelData.image
                            implicitSize: Theme.px(40)
                            source: Quickshell.iconPath(/\/$|^[^.]*$/.test(f.modelData.name) ? "folder" : "text-x-generic", "text-x-generic")
                        }
                        MouseArea {
                            id: dragArea
                            anchors.fill: parent
                            drag.target: tile
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["xdg-open", f.modelData.path])
                            onReleased: { tile.x = 0; tile.y = 0 }
                        }
                    }
                    Text {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                        text: f.modelData.name; color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                    }
                    MouseArea {
                        visible: fh.hovered
                        anchors { right: parent.right; top: parent.top; margins: -Theme.px(4) }
                        width: Theme.px(18); height: width
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Shelf.remove(f.modelData.path)
                        Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.error }
                        Glyph { anchors.centerIn: parent; text: "\uf00d"; size: Theme.px(8); color: Theme.pitch }
                    }
                }
            }
        }
    }
}
