import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Glance: hover the now-playing module and the pill opens into the player:
// cover · title · transport · seek bar · synced lyrics (click a line to jump there).
// Ideas: impasto IslandSummary + LyricsDetail, caelestia lyric list; reimplemented.
Item {
    id: root
    implicitWidth: Theme.px(560)
    implicitHeight: Theme.px(300)

    Row {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(14)
        ClippingRectangle {
            width: Theme.px(72); height: width; radius: Theme.px(12); color: Theme.pitchCard
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(256, 256) }
            Glyph { anchors.centerIn: parent; visible: Media.art === ""; text: "\uf001"; size: Theme.px(20); color: Theme.pillDim }
        }
        Column {
            width: parent.width - Theme.px(72) - Theme.px(150) - parent.spacing * 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(3)
            Text { width: parent.width; elide: Text.ElideRight; text: Media.title; color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
            Text { width: parent.width; elide: Text.ElideRight; text: Media.artist; color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            Row {
                spacing: Theme.px(2); height: Theme.px(16)
                Repeater {
                    model: Wave.bars
                    delegate: Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: Theme.px(3); radius: 1
                        height: Math.max(Theme.px(2), Theme.px(16) * (Media.playing ? Wave.levels[index] : 0))
                        color: Theme.primary; opacity: 0.8
                    }
                }
            }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(6)
            Hoverable { width: Theme.px(40); height: width; hoverScale: 1.12; onClicked: Media.previous()
                Glyph { anchors.centerIn: parent; text: "\uf048"; size: Theme.px(13); color: Theme.pillText } }
            Hoverable { width: Theme.px(44); height: width; hoverScale: 1.12; onClicked: Media.toggle()
                Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.pillText }
                Glyph { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; size: Theme.px(13); color: Theme.pitch } }
            Hoverable { width: Theme.px(40); height: width; hoverScale: 1.12; onClicked: Media.next()
                Glyph { anchors.centerIn: parent; text: "\uf051"; size: Theme.px(13); color: Theme.pillText } }
        }
    }

    // seek bar
    Item {
        id: seek
        anchors { left: parent.left; right: parent.right; top: head.bottom; margins: Theme.px(16); topMargin: Theme.px(12) }
        height: Theme.px(16)
        readonly property real frac: Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0
        Text { id: tl; anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: Media.fmt(Media.position); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); features: { "tnum": 1 } } }
        Text { id: tr; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: Media.fmt(Media.length); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); features: { "tnum": 1 } } }
        Rectangle {
            id: track
            anchors { left: tl.right; right: tr.left; leftMargin: Theme.px(10); rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
            height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.12)
            Rectangle { height: parent.height; radius: 2; width: parent.width * seek.frac; color: Theme.pillText }
            Rectangle { x: parent.width * seek.frac - width / 2; anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(10); height: width; radius: width / 2; color: Theme.pillText }
            MouseArea { anchors { fill: parent; topMargin: -Theme.px(8); bottomMargin: -Theme.px(8) }
                enabled: Media.canSeek; cursorShape: Qt.PointingHandCursor; onClicked: m => Media.seek(m.x / width) }
        }
    }

    // synced lyrics, current line centred
    Item {
        anchors { left: parent.left; right: parent.right; top: seek.bottom; bottom: parent.bottom; margins: Theme.px(16); topMargin: Theme.px(8) }
        clip: true
        Text {
            anchors.centerIn: parent
            visible: Lyrics.status !== "ready"
            text: Lyrics.status === "loading" ? "finding lyrics…" : "no synced lyrics for this one"
            color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true }
        }
        ListView {
            id: lyr
            anchors.fill: parent
            visible: Lyrics.status === "ready"
            model: Lyrics.lines
            currentIndex: Math.max(0, Lyrics.index)
            interactive: false
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: height / 2 - Theme.px(14)
            preferredHighlightEnd: height / 2 + Theme.px(14)
            highlightMoveDuration: 380
            delegate: MouseArea {
                id: ln
                required property var modelData
                required property int index
                readonly property bool cur: index === Lyrics.index
                width: lyr.width; height: Theme.px(28)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Lyrics.seekTo(modelData.t)
                Text {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: ln.modelData.text || "♪"
                    color: ln.cur ? Theme.pillText : ln.containsMouse ? Theme.primary : Theme.pillDim
                    opacity: ln.cur ? 1 : Math.max(0.25, 0.75 - Math.abs(ln.index - Lyrics.index) * 0.18)
                    scale: ln.cur ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: 200 } }
                    font { family: Theme.fontMono; pixelSize: Theme.px(ln.cur ? 14 : 12); weight: ln.cur ? Font.Bold : Font.Normal }
                }
            }
        }
    }
}
