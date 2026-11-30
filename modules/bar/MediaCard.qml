import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// The player card: a popup that grows up out of the dock. It is a normal popup, so it sits above windows only
// while open and closes the moment you click anywhere else.
Item {
    id: root
    implicitWidth: Theme.px(440)
    implicitHeight: Theme.px(250)

    Glass {
        anchors.fill: parent
        radius: Theme.rCard
        fill: Qt.rgba(Theme.raised.r, Theme.raised.g, Theme.raised.b, 0.86)
    }

    Row {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(20) }
        spacing: Theme.px(18)
        ClippingRectangle {
            width: Theme.px(104); height: width; radius: Theme.px(20); color: Theme.card
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(256, 256) }
            Glyph { anchors.centerIn: parent; text: "\uf001"; size: Theme.px(36); visible: Media.art === ""; color: Theme.textFaint }
        }
        Column {
            width: parent.width - Theme.px(122)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(5)
            Text { width: parent.width; elide: Text.ElideRight; text: Media.title; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.px(21); weight: Font.DemiBold } }
            Text { width: parent.width; elide: Text.ElideRight; text: Media.artist; color: Theme.textDim; font { family: Theme.fontText; pixelSize: Theme.px(14) } }
            Text {
                width: parent.width; elide: Text.ElideRight
                visible: Media.player?.identity !== undefined
                text: Media.player?.identity ?? ""
                color: Theme.textFaint
                font { family: Theme.fontMono; pixelSize: Theme.px(11); letterSpacing: Theme.px(1) }
            }
        }
    }

    // the line being sung
    Text {
        id: lyric
        anchors { left: parent.left; right: parent.right; top: head.bottom; margins: Theme.px(20); topMargin: Theme.px(12) }
        height: Theme.px(22)
        text: Lyrics.line
        elide: Text.ElideRight
        color: Theme.primary
        font { family: Theme.fontText; pixelSize: Theme.px(15); italic: true }
    }

    // progress
    Item {
        id: prog
        anchors { left: parent.left; right: parent.right; top: lyric.bottom; margins: Theme.px(20); topMargin: Theme.px(8) }
        height: Theme.px(22)
        readonly property real frac: Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0
        Rectangle { id: track; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: Theme.px(5); radius: height / 2; color: Theme.hairline
            Rectangle { height: parent.height; radius: height / 2; color: Theme.primary; width: parent.width * prog.frac }
            Rectangle { x: parent.width * prog.frac - width / 2; anchors.verticalCenter: parent.verticalCenter; width: Theme.px(13); height: width; radius: width / 2; color: Theme.text; visible: seekArea.containsMouse || seekArea.pressed }
        }
        MouseArea {
            id: seekArea; anchors.fill: parent; hoverEnabled: true; enabled: Media.canSeek
            cursorShape: Media.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: m => Media.seek(m.x / width)
            onPositionChanged: m => { if (pressed) Media.seek(m.x / width) }
        }
    }
    Text { anchors { left: parent.left; leftMargin: Theme.px(20); bottom: parent.bottom; bottomMargin: Theme.px(18) } text: Media.fmt(Media.position); color: Theme.textDim; font { family: Theme.fontMono; pixelSize: Theme.px(12) } }
    Text { anchors { right: parent.right; rightMargin: Theme.px(20); bottom: parent.bottom; bottomMargin: Theme.px(18) } text: Media.fmt(Media.length); color: Theme.textDim; font { family: Theme.fontMono; pixelSize: Theme.px(12) } }

    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(10) }
        spacing: Theme.px(28)
        Hoverable { width: Theme.px(40); height: Theme.px(36); onClicked: Media.previous(); Glyph { anchors.centerIn: parent; text: "\uf048"; size: Theme.px(18) } }
        Hoverable { width: Theme.px(48); height: Theme.px(36); onClicked: Media.toggle(); Glyph { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; size: Theme.px(24); color: Theme.primary } }
        Hoverable { width: Theme.px(40); height: Theme.px(36); onClicked: Media.next(); Glyph { anchors.centerIn: parent; text: "\uf051"; size: Theme.px(18) } }
    }
}
