import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Song recognition in the pill: listening rings → result card (or "no match").
Item {
    id: root
    readonly property string st: Recognize.state
    implicitWidth: st === "found" ? Theme.px(440) : Theme.px(300)
    implicitHeight: st === "found" ? Theme.px(86) : Theme.px(50)
    HoverHandler { onHoveredChanged: Recognize.hold = hovered }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.st === "failed" ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: m => { if (m.button === Qt.RightButton || root.st === "failed") Recognize.dismiss() }
    }

    // listening
    Row {
        visible: root.st === "listening"
        anchors { left: parent.left; leftMargin: Theme.px(18); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(14)
        Item {
            width: Theme.px(30); height: width
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: 3
                delegate: Rectangle {
                    id: ring
                    required property int index
                    anchors.centerIn: parent
                    width: parent.width; height: width; radius: width / 2
                    color: "transparent"; border.width: Theme.px(2); border.color: Theme.primary
                    SequentialAnimation {
                        running: root.st === "listening"; loops: Animation.Infinite
                        PauseAnimation { duration: ring.index * 400 }
                        ParallelAnimation {
                            NumberAnimation { target: ring; property: "scale"; from: 0.3; to: 1.4; duration: 1200; easing.type: Easing.OutCubic }
                            NumberAnimation { target: ring; property: "opacity"; from: 1; to: 0; duration: 1200 }
                        }
                        PauseAnimation { duration: (2 - ring.index) * 400 }
                    }
                }
            }
            Glyph { anchors.centerIn: parent; text: "\uf001"; size: Theme.px(11); color: Theme.primary }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text { text: "Listening…"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
            Text { text: "what's this song?"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }
    }

    // failed
    Row {
        visible: root.st === "failed"
        anchors { left: parent.left; leftMargin: Theme.px(18); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(12)
        Glyph { text: "\uf05e"; size: Theme.px(14); color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text { text: "Couldn't tell"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
            Text { text: Recognize.result.error; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }
    }

    // found
    Item {
        visible: root.st === "found"
        anchors.fill: parent
        ClippingRectangle {
            id: cover
            anchors { left: parent.left; leftMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
            width: Theme.px(58); height: width; radius: Theme.px(10); color: Theme.pitchCard
            Image { anchors.fill: parent; source: Recognize.result.art; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        }
        Column {
            anchors { left: cover.right; leftMargin: Theme.px(14); right: btns.left; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
            spacing: Theme.px(2)
            Text { text: "That's"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } }
            Text { width: parent.width; elide: Text.ElideRight; text: Recognize.result.title; color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
            Text { width: parent.width; elide: Text.ElideRight; text: Recognize.result.artist; color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
        }
        Column {
            id: btns
            anchors { right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
            spacing: Theme.px(6)
            component B: MouseArea {
                id: b
                property string label: ""
                width: Theme.px(92); height: Theme.px(26)
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.wash(b.containsMouse ? 0.14 : 0.08) }
                Text { anchors.centerIn: parent; text: b.label; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Medium } }
            }
            B { label: "Spotify"; onClicked: { Quickshell.execDetached(["xdg-open", "spotify:search:" + encodeURIComponent(Recognize.result.artist + " " + Recognize.result.title)]); Recognize.dismiss() } }
            B { label: "Copy"; onClicked: { Quickshell.execDetached(["wl-copy", Recognize.result.artist + " - " + Recognize.result.title]); Recognize.dismiss() } }
        }
    }
}
