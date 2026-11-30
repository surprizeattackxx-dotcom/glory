import QtQuick
import Quickshell
import qs.core
import qs.services

// Quiet widgets on the TV: a huge thin clock, the date, and — when music plays — the line being sung.
Item {
    id: root
    anchors.fill: parent
    SystemClock { id: clk; precision: SystemClock.Seconds }

    // big now-playing screen while music plays (Settings → Wallpaper → TV)
    readonly property bool big: Config.s.tvNowPlaying && Media.active && Media.playing

    Column {
        id: clock
        // the depth clock (behind the character) replaces this one when it's on
        visible: !root.big && Config.s.depthClock === "off"
        x: Theme.px(150); y: parent.height * 0.5 - height / 2
        spacing: Theme.px(6)
        Row {
            spacing: Theme.px(14)
            Text {
                text: Qt.formatTime(clk.date, "HH")
                color: Theme.text
                font { family: Theme.fontDisplay; weight: Font.ExtraLight; pixelSize: Theme.px(230) }
                renderType: Text.NativeRendering
            }
            Text {
                text: Qt.formatTime(clk.date, "mm")
                color: Theme.primary
                font { family: Theme.fontDisplay; weight: Font.Light; pixelSize: Theme.px(230) }
                renderType: Text.NativeRendering
                Behavior on color { ColorAnimation { duration: Motion.colour } }
            }
        }
        Text {
            leftPadding: Theme.px(6)
            text: Qt.formatDate(clk.date, "dddd · d MMMM").toUpperCase()
            color: Theme.textDim
            font { family: Theme.fontText; weight: Font.Medium; pixelSize: Theme.px(24); letterSpacing: Theme.px(8) }
        }
    }

    // now playing + synced line
    Item {
        id: np
        readonly property bool show: Media.active && Media.title !== "" && !root.big
        opacity: show ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.crossfade; easing.type: Easing.OutCubic } }
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Theme.px(150) }
        height: Theme.px(190)

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.px(14)
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Lyrics.prev
                color: Theme.textFaint
                font { family: Theme.fontText; pixelSize: Theme.px(22) }
                elide: Text.ElideRight; width: Math.min(implicitWidth, np.width * 0.7)
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                id: cur
                anchors.horizontalCenter: parent.horizontalCenter
                text: Lyrics.line !== "" ? Lyrics.line : Media.title
                color: Theme.text
                wrapMode: Text.WordWrap
                width: np.width * 0.62
                horizontalAlignment: Text.AlignHCenter
                font { family: Theme.fontDisplay; weight: Font.DemiBold; pixelSize: Theme.px(Lyrics.line !== "" ? 46 : 34) }
                // each new line swells in
                onTextChanged: swell.restart()
                SequentialAnimation { id: swell
                    PropertyAction { target: cur; property: "opacity"; value: 0.0 }
                    ParallelAnimation {
                        NumberAnimation { target: cur; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                        NumberAnimation { target: cur; property: "scale"; from: 0.97; to: 1; duration: 320; easing.type: Easing.OutCubic }
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Lyrics.line !== "" ? Lyrics.next : Media.artist
                color: Theme.textDim
                font { family: Theme.fontText; pixelSize: Theme.px(22) }
                elide: Text.ElideRight; width: Math.min(implicitWidth, np.width * 0.7)
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    TvNowPlaying {
        anchors.fill: parent
        opacity: root.big ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    }
}
