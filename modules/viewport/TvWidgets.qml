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

    // holiday countdown pill (top-right, visible even with depthClock or tvNowPlaying)
    Rectangle {
        visible: Desk.festive && Config.s.holidayCountdown
        anchors { top: parent.top; right: parent.right; topMargin: Theme.px(44); rightMargin: Theme.px(64) }
        width: hcTxt.implicitWidth + Theme.px(28)
        height: Theme.px(38)
        radius: height / 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
        border.width: 1; border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35)
        Text {
            id: hcTxt
            anchors.centerIn: parent
            text: "❄  " + Desk.holidayCountdown(clk.date).toUpperCase()
            color: Theme.primary
            font { family: Theme.fontMono; weight: Font.Bold; pixelSize: Theme.px(14); letterSpacing: Theme.px(2.5) }
        }
    }

    // ambient weather + next calendar event on the TV when idle
    Column {
        visible: !root.big && Config.s.tvAmbient && (Stats.hasWeather || Cal.next !== null)
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Theme.px(120); bottomMargin: Theme.px(90) }
        spacing: Theme.px(18)

        Row {
            visible: Stats.hasWeather
            anchors.right: parent.right
            spacing: Theme.px(16)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Stats.weatherIcon
                color: Theme.primary
                font { family: Theme.fontMono; pixelSize: Theme.px(44) }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: Math.round(Stats.tempF) + Stats.unit
                    color: Theme.text
                    font { family: Theme.fontDisplay; weight: Font.Light; pixelSize: Theme.px(48) }
                }
                Text {
                    text: (Stats.place ? Stats.place + " · " : "") + Math.round(Stats.hiF) + "° / " + Math.round(Stats.loF) + "°"
                    color: Theme.textDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(15) }
                }
            }
        }

        Column {
            visible: Cal.next !== null
            anchors.right: parent.right
            spacing: Theme.px(4)
            Text {
                anchors.right: parent.right
                text: "NEXT UP · " + (Cal.next ? Cal.when(Cal.next).toUpperCase() : "")
                color: Theme.primary
                font { family: Theme.fontMono; pixelSize: Theme.px(13); letterSpacing: Theme.px(2); weight: Font.Bold }
            }
            Text {
                anchors.right: parent.right
                width: Theme.px(520)
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                text: Cal.next?.title ?? ""
                color: Theme.text
                font { family: Theme.fontText; pixelSize: Theme.px(24); weight: Font.Medium }
            }
            Text {
                anchors.right: parent.right
                text: Cal.next ? (Cal.span(Cal.next) + (Cal.next.loc ? "  ·  " + Cal.next.loc : "")) : ""
                color: Theme.textDim
                font { family: Theme.fontMono; pixelSize: Theme.px(14) }
            }
        }
    }

    // room-scale desk status strip (bottom-left on the TV when idle)
    Row {
        visible: !root.big && Config.s.tvAmbient && (Steam.active || Rec.busy || Focus.active || Caffeine.on || Timers.items.length > 0)
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: Theme.px(120); bottomMargin: Theme.px(90) }
        spacing: Theme.px(14)

        Row {
            visible: Steam.active
            spacing: Theme.px(8)
            Text { text: "\uf1b6"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(18) } anchors.verticalCenter: parent.verticalCenter }
            Text { text: (Steam.app || "Steam") + " · " + Math.round(Steam.progress * 100) + "%"; color: Theme.text
                font { family: Theme.fontMono; pixelSize: Theme.px(16) } anchors.verticalCenter: parent.verticalCenter }
        }
        Row {
            visible: Timers.items.length > 0
            spacing: Theme.px(8)
            Text { text: "\uf253"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(18) } anchors.verticalCenter: parent.verticalCenter }
            Text { text: Timers.items.length > 0 ? Timers.text(Timers.items[0]) : ""; color: Theme.text
                font { family: Theme.fontMono; pixelSize: Theme.px(16) } anchors.verticalCenter: parent.verticalCenter }
        }
        Row {
            visible: Rec.busy
            spacing: Theme.px(8)
            Rectangle { width: Theme.px(10); height: width; radius: width / 2; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "REC"; color: Theme.error; font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } anchors.verticalCenter: parent.verticalCenter }
        }
        Text {
            visible: Focus.active
            text: "FOCUS"
            color: Theme.primary
            font { family: Theme.fontMono; pixelSize: Theme.px(14); letterSpacing: Theme.px(2); weight: Font.Bold }
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            visible: Caffeine.on
            text: "AWAKE"
            color: Theme.textDim
            font { family: Theme.fontMono; pixelSize: Theme.px(14); letterSpacing: Theme.px(2) }
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    TvNowPlaying {
        anchors.fill: parent
        opacity: root.big ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    }
}
