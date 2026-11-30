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

    TvNowPlaying {
        anchors.fill: parent
        opacity: root.big ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    }
}
