import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// The TV's big now-playing screen: dimmed wallpaper, huge cover with a soft glow,
// title / artist, progress, the audio wave and the synced lyrics scrolling past.
Item {
    id: root

    // dim the wallpaper behind so the text reads from the couch
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.72) }
            GradientStop { position: 0.6; color: Qt.rgba(0, 0, 0, 0.55) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.35) }
        }
    }

    Item {
        id: left
        anchors { left: parent.left; leftMargin: parent.width * 0.07; verticalCenter: parent.verticalCenter }
        width: parent.height * 0.46; height: width

        // glow from the cover's colours
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.06; height: width; radius: Theme.px(40)
            color: Theme.primary; opacity: 0.18 + Wave.levels[0] * 0.25
            scale: 1.0 + Wave.levels[1] * 0.03
        }
        ClippingRectangle {
            anchors.fill: parent
            radius: Theme.px(28)
            color: Theme.card
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(1024, 1024) }
        }
    }

    Column {
        id: info
        anchors { left: left.right; leftMargin: parent.width * 0.05; right: parent.right; rightMargin: parent.width * 0.07; top: left.top }
        spacing: Theme.px(10)
        Text {
            width: parent.width; elide: Text.ElideRight
            text: Media.title; color: "white"
            font { family: "Inter Display"; weight: Font.Black; pixelSize: root.height * 0.06 }
        }
        Text {
            width: parent.width; elide: Text.ElideRight
            text: Media.artist; color: Qt.rgba(1, 1, 1, 0.7)
            font { family: "Inter Display"; weight: Font.Medium; pixelSize: root.height * 0.03 }
        }
        Item { width: 1; height: Theme.px(10) }
        // progress + wave
        Row {
            spacing: Theme.px(16)
            Text { text: Media.fmt(Media.position); color: Qt.rgba(1, 1, 1, 0.6); anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: root.height * 0.016; features: { "tnum": 1 } } }
            Item {
                width: info.width * 0.55; height: Theme.px(26)
                anchors.verticalCenter: parent.verticalCenter
                WavyProgress {
                    anchors.fill: parent
                    visible: Config.s.wavy
                    line: true; music: true
                    progress: Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0
                    stroke: Theme.px(5); amp: Theme.px(5); waves: Theme.px(46)
                    fill: "white"; track: Qt.rgba(1, 1, 1, 0.2)
                }
                Rectangle {
                    visible: !Config.s.wavy
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: Theme.px(6); radius: 3; color: Qt.rgba(1, 1, 1, 0.18)
                    Rectangle { height: parent.height; radius: 3; color: "white"
                        width: parent.width * (Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0) }
                }
            }
            Text { text: Media.fmt(Media.length); color: Qt.rgba(1, 1, 1, 0.6); anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: root.height * 0.016; features: { "tnum": 1 } } }
            Row {
                spacing: Theme.px(4); height: Theme.px(30)
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: Wave.bars
                    delegate: Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.px(4); radius: 2
                        height: Math.max(Theme.px(4), Theme.px(30) * Wave.levels[index])
                        color: Theme.primary
                    }
                }
            }
        }
    }

    // synced lyrics: current line big, the next ones fading
    ListView {
        id: lyr
        anchors { left: info.left; right: info.right; top: info.bottom; topMargin: Theme.px(30); bottom: left.bottom }
        visible: Lyrics.status === "ready"
        clip: true
        interactive: false
        model: Lyrics.lines
        currentIndex: Math.max(0, Lyrics.index)
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: root.height * 0.07
        highlightMoveDuration: 420
        delegate: Text {
            required property var modelData
            required property int index
            readonly property bool cur: index === Lyrics.index
            width: lyr.width
            wrapMode: Text.WordWrap
            text: modelData.text || "♪"
            color: "white"
            opacity: cur ? 1 : index < Lyrics.index ? 0.15 : Math.max(0.12, 0.55 - (index - Lyrics.index) * 0.12)
            Behavior on opacity { NumberAnimation { duration: 300 } }
            font { family: "Inter Display"; weight: cur ? Font.ExtraBold : Font.DemiBold; pixelSize: root.height * (cur ? 0.045 : 0.034) }
            topPadding: Theme.px(8); bottomPadding: Theme.px(8)
        }
    }
    Text {
        anchors { left: info.left; top: info.bottom; topMargin: Theme.px(40) }
        visible: Lyrics.status !== "ready"
        text: Lyrics.status === "loading" ? "finding lyrics…" : ""
        color: Qt.rgba(1, 1, 1, 0.45)
        font { family: "Inter Display"; italic: true; pixelSize: root.height * 0.025 }
    }
}
