import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// Workspace peek popup: hover a workspace pill for live Screencopy previews of its windows.
PopupWindow {
    id: peek
    required property Item fallbackAnchor
    property var ws: null
    property Item anchorItem: null
    property bool restMode: true

    function request(w, item) {
        if (w && Config.s.wsPreviews && restMode && w.toplevels.values.length > 0) {
            peekHide.stop(); ws = w; anchorItem = item; peekShow.restart()
        } else { peekShow.stop(); peekHide.restart() }
    }
    function showImmediate(w) { ws = w; anchorItem = null; visible = true }
    function hide() { peekShow.stop(); peekHide.stop(); visible = false }

    Timer { id: peekShow; interval: 320; onTriggered: peek.visible = true }
    Timer { id: peekHide; interval: 260; onTriggered: if (!peekHov.hovered) peek.visible = false }

    visible: false
    anchor.item: anchorItem ?? fallbackAnchor
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.margins.top: -Theme.px(14)
    anchor.adjustment: PopupAdjustment.Slide
    readonly property var wins: ws ? ws.toplevels.values : []
    implicitWidth: Math.max(Theme.px(200), peekRow.implicitWidth + Theme.px(24))
    implicitHeight: peekRow.implicitHeight + Theme.px(24)
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: Theme.skin === "block" ? Theme.px(10) : Theme.px(16)
        color: Theme.pitch
        border.width: Theme.pillEdgeW; border.color: Theme.pillEdge
        HoverHandler { id: peekHov; onHoveredChanged: if (!hovered) peekHide.restart(); else peekHide.stop() }
        Row {
            id: peekRow
            anchors.centerIn: parent
            spacing: Theme.px(10)
            Repeater {
                model: peek.visible ? peek.wins.slice(0, 5) : []
                delegate: MouseArea {
                    id: th
                    required property var modelData
                    width: Theme.px(220); height: shot.height + Theme.px(26)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { th.modelData.wayland?.activate(); peek.visible = false }
                    scale: containsMouse ? 1.03 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Rectangle {
                        id: frame
                        width: parent.width; height: shot.height
                        radius: Theme.px(10); color: Theme.pitchCard
                        border.width: th.containsMouse ? 2 : 0; border.color: Theme.primary
                        clip: true
                        ScreencopyView {
                            id: shot
                            width: parent.width
                            height: hasContent && sourceSize.width > 0 ? Math.min(Theme.px(160), width * sourceSize.height / sourceSize.width) : Theme.px(124)
                            captureSource: peek.visible ? th.modelData.wayland : null
                            live: true
                            constraintSize: Qt.size(width * 2, Theme.px(320))
                        }
                    }
                    Text {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: Theme.px(22); verticalAlignment: Text.AlignVCenter
                        text: th.modelData.title; elide: Text.ElideRight; color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                    }
                }
            }
        }
    }
}
