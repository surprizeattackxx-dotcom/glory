import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components

// Spotlight honeycomb grid with wheel-to-select and draggable scrollbar.
Item {
    id: hex
    required property var results
    required property int sel
    signal select(int idx)
    signal activateItem(var item)

    width: parent.width
    readonly property int cols: 6
    readonly property real r: Theme.px(33)
    readonly property real hw: r * 1.7320508
    readonly property real rowH: r * 1.5
    readonly property int rows: Math.ceil(results.length / cols)
    readonly property int shownRows: Math.min(rows, 3)
    height: visible ? (shownRows - 1) * rowH + r * 2 + Theme.px(24) : 0
    clip: true

    readonly property int selRow: Math.floor(sel / cols)
    property real scrollRow: 0
    property bool barDrag: false
    readonly property real maxRow: Math.max(0, rows - shownRows)
    function followSel() {
        if (barDrag) return
        if (selRow < scrollRow) scrollRow = Math.max(0, selRow)
        else if (selRow >= scrollRow + shownRows) scrollRow = Math.min(maxRow, selRow - shownRows + 1)
    }
    onSelRowChanged: followSel()
    Component.onCompleted: followSel()
    Behavior on scrollRow { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Item {
        id: comb
        x: (hex.width - (hex.cols + 0.5) * hex.hw) / 2
        y: Theme.px(12) - hex.scrollRow * hex.rowH
        Repeater {
            model: hex.visible ? hex.results : []
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property int rr: Math.floor(index / hex.cols)
                readonly property int cc: index % hex.cols
                readonly property bool on: index === hex.sel
                width: hex.hw; height: hex.r * 2
                x: cc * hex.hw + (rr % 2 ? hex.hw / 2 : 0)
                y: rr * hex.rowH
                z: on ? 10 : 0
                scale: on ? 1.12 : hm.containsMouse ? 1.05 : 0.94
                Behavior on scale { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.002 } }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: cell.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Theme.pitchCard
                        strokeColor: cell.on ? Theme.primary : Qt.rgba(1, 1, 1, 0.08); strokeWidth: cell.on ? 2 : 1
                        joinStyle: ShapePath.RoundJoin
                        startX: cell.width / 2; startY: 1
                        PathLine { x: cell.width - 1; y: cell.height * 0.25 }
                        PathLine { x: cell.width - 1; y: cell.height * 0.75 }
                        PathLine { x: cell.width / 2; y: cell.height - 1 }
                        PathLine { x: 1; y: cell.height * 0.75 }
                        PathLine { x: 1; y: cell.height * 0.25 }
                        PathLine { x: cell.width / 2; y: 1 }
                    }
                }
                readonly property bool isApp: cell.modelData.kind === "app" || cell.modelData.kind === "win"
                IconImage { anchors.centerIn: parent; implicitSize: hex.r * 0.95; visible: cell.isApp
                    source: Quickshell.iconPath(cell.modelData.icon ?? "", "application-x-executable") }
                Glyph { anchors.centerIn: parent; visible: !cell.isApp; text: cell.modelData.glyph ?? ""; size: hex.r * 0.55; color: Theme.primary }
                MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onEntered: hex.select(cell.index); onClicked: hex.activateItem(cell.modelData) }
            }
        }
    }

    Item {
        id: hexBar
        visible: hex.visible && Config.s.spotScroll && hex.maxRow > 0
        width: Theme.px(14)
        anchors { right: parent.right; rightMargin: Theme.px(2); top: parent.top; bottom: parent.bottom
                  topMargin: Theme.px(12); bottomMargin: Theme.px(12) }
        Rectangle {
            id: track
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.px(4); height: parent.height; radius: width / 2
            color: Qt.rgba(1, 1, 1, 0.07)
        }
        Rectangle {
            id: thumb
            width: Theme.px(4)
            height: Math.max(Theme.px(28), track.height * Math.min(1, hex.shownRows / Math.max(1, hex.rows)))
            radius: width / 2
            color: hex.barDrag || thumbHov.hovered ? Theme.primary : Theme.pillDim
            opacity: hex.barDrag || thumbHov.hovered ? 1 : 0.55
            x: (parent.width - width) / 2
            y: hex.maxRow > 0 ? (track.height - height) * Math.max(0, Math.min(1, hex.scrollRow / hex.maxRow)) : 0
            Behavior on y { enabled: !hex.barDrag; NumberAnimation { duration: 120 } }
            HoverHandler { id: thumbHov }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function scrub(py) {
                const span = track.height - thumb.height
                const t = Math.max(0, Math.min(1, (py - thumb.height / 2) / Math.max(1, span)))
                hex.scrollRow = t * hex.maxRow
                const row = Math.round(hex.scrollRow)
                hex.select(Math.min(hex.results.length - 1, row * hex.cols + (hex.sel % hex.cols)))
            }
            onPressed: m => { hex.barDrag = true; scrub(m.y) }
            onPositionChanged: m => { if (pressed) scrub(m.y) }
            onReleased: hex.barDrag = false
            onCanceled: hex.barDrag = false
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: w => {
            const step = w.angleDelta.y > 0 ? -1 : 1
            hex.scrollRow = Math.max(0, Math.min(hex.maxRow, Math.round(hex.scrollRow) + step))
            w.accepted = true
        }
    }
}
