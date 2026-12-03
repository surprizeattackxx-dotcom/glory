import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components

// Spotlight list results with draggable scrollbar and wheel-to-select.
ListView {
    id: list
    required property var results
    required property int sel
    signal select(int idx)
    signal activateItem(var item)

    width: parent.width
    height: visible ? Math.min(contentHeight, Theme.px(48) * 7 + Theme.px(24) * 2) : 0
    model: results
    section.property: results.length && results.some(r => r.section !== results[0].section) ? "section" : ""
    section.delegate: Item {
        width: list.width; height: Theme.px(24)
        Text {
            anchors { left: parent.left; leftMargin: Theme.px(10); bottom: parent.bottom; bottomMargin: Theme.px(3) }
            text: section.toUpperCase(); color: Theme.pillDim; visible: section !== ""
            font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.4) }
        }
    }
    currentIndex: sel
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    highlightMoveDuration: 90
    highlight: Rectangle { radius: Theme.px(10); color: Theme.pitchCard }

    ScrollBar.vertical: ScrollBar {
        id: sb
        policy: Config.s.spotScroll ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
        width: Theme.px(10)
        minimumSize: 0.08
        contentItem: Rectangle {
            implicitWidth: Theme.px(4)
            radius: width / 2
            color: sb.pressed ? Theme.primary
                 : sb.hovered ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.6)
                 : Theme.pillDim
            opacity: sb.pressed || sb.hovered ? 1 : 0.5
        }
        background: Item {}
    }
    onSelChanged: if (visible && !sb.pressed) positionViewAtIndex(sel, ListView.Contain)
    onContentYChanged: if (sb.pressed && results.length > 1) {
        const span = Math.max(0.0001, 1 - sb.size)
        const t = Math.max(0, Math.min(1, sb.position / span))
        select(Math.round(t * (results.length - 1)))
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: w => {
            const step = w.angleDelta.y > 0 ? -1 : 1
            select(Math.max(0, Math.min(results.length - 1, sel + step)))
            w.accepted = true
        }
    }
    delegate: Item {
        id: row
        required property var modelData
        required property int index
        width: list.width; height: Theme.px(48)
        Row {
            anchors { left: parent.left; leftMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
            spacing: Theme.px(12)
            Rectangle {
                width: Theme.px(28); height: width; radius: width / 2
                color: Qt.rgba(1, 1, 1, 0.07)
                anchors.verticalCenter: parent.verticalCenter
                IconImage { anchors.centerIn: parent; implicitSize: Theme.px(22); visible: row.modelData.kind === "app" || row.modelData.kind === "win"
                    source: Quickshell.iconPath(row.modelData.icon ?? "", "application-x-executable") }
                Glyph { anchors.centerIn: parent; visible: row.modelData.kind !== "app" && row.modelData.kind !== "win"; text: row.modelData.glyph ?? ""; size: Theme.px(13); color: Theme.primary }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: list.width - Theme.px(70)
                Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.name; color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Medium } }
                Text { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: row.modelData.sub; color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
            }
        }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: list.select(row.index); onClicked: list.activateItem(row.modelData) }
    }
}
