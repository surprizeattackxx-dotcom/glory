import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Control-center state of the pill: media player · toggle buttons · sliders.
// (Layout after ChillPill-Shell's control center.)
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitHeight: col.implicitHeight + Theme.px(32)
    onActiveChanged: if (active) { forceActiveFocus(); Net.refresh() }
    Keys.onEscapePressed: done()

    component Card: Rectangle { radius: Theme.px(12); color: Theme.pitchCard }

    component Toggle: MouseArea {
        id: t
        property string glyph: ""
        property string label: ""
        property bool on: false
        width: (col.width - Theme.px(24)) / 4; height: Theme.px(36)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent; radius: Theme.px(10)
            color: t.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Qt.rgba(1, 1, 1, t.containsMouse ? 0.10 : 0.06)
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        Row {
            anchors.centerIn: parent
            spacing: Theme.px(6)
            Glyph { text: t.glyph; size: Theme.px(12); color: t.on ? Theme.primary : Theme.pillDim; anchors.verticalCenter: parent.verticalCenter }
            Text { text: t.label; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(11) }
            anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, t.width - Theme.px(34)); elide: Text.ElideRight }
        }
    }

    component Slider: Row {
        id: s
        property string glyph: ""
        property real value: 0
        signal moved(real v)
        spacing: Theme.px(12)
        width: col.width
        Glyph { text: s.glyph; size: Theme.px(13); color: Theme.pillDim; width: Theme.px(16); anchors.verticalCenter: parent.verticalCenter }
        Item {
            width: parent.width - Theme.px(80); height: Theme.px(18)
            anchors.verticalCenter: parent.verticalCenter
            Rectangle { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } height: Theme.px(5); radius: height / 2; color: Qt.rgba(1, 1, 1, 0.12)
                Rectangle { height: parent.height; radius: height / 2; width: parent.width * Math.min(1, s.value); color: Theme.pillText } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onPressed: m => s.moved(Math.max(0, Math.min(1, m.x / width)))
                onPositionChanged: m => { if (pressed) s.moved(Math.max(0, Math.min(1, m.x / width))) }
                onWheel: w => s.moved(Math.max(0, Math.min(1, s.value + (w.angleDelta.y > 0 ? 0.03 : -0.03)))) }
        }
        Text { text: Math.round(s.value * 100) + "%"; color: Theme.pillDim; width: Theme.px(40); horizontalAlignment: Text.AlignRight
            font { family: Theme.fontMono; pixelSize: Theme.px(11) }
            anchors.verticalCenter: parent.verticalCenter }
    }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(14)

        // media
        Item {
            width: parent.width
            height: Media.active ? Theme.px(96) : Theme.px(44)
            Row {
                id: mhead
                width: parent.width
                spacing: Theme.px(12)
                ClippingRectangle {
                    width: Theme.px(44); height: width; radius: Theme.px(8); color: Theme.pitchCard
                    Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(128, 128) }
                    Glyph { anchors.centerIn: parent; text: "\uf001"; size: Theme.px(16); visible: Media.art === ""; color: Theme.pillDim }
                }
                Column {
                    width: parent.width - Theme.px(44) - Theme.px(130)
                    anchors.verticalCenter: parent.verticalCenter
                    Text { width: parent.width; elide: Text.ElideRight; text: Media.active ? Media.title : "Nothing playing"; color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
                    Text { width: parent.width; elide: Text.ElideRight; text: Media.artist; visible: text !== ""; color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                }
                Row {
                    visible: Media.active
                    spacing: Theme.px(6)
                    anchors.verticalCenter: parent.verticalCenter
                    Hoverable { width: Theme.px(36); height: Theme.px(36); hoverScale: 1.1; onClicked: Media.previous(); Glyph { anchors.centerIn: parent; text: "\uf048"; size: Theme.px(12); color: Theme.pillText } }
                    Hoverable { width: Theme.px(36); height: Theme.px(36); hoverScale: 1.1; onClicked: Media.toggle()
                        Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.10) }
                        Glyph { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; size: Theme.px(12); color: Theme.pillText } }
                    Hoverable { width: Theme.px(36); height: Theme.px(36); hoverScale: 1.1; onClicked: Media.next(); Glyph { anchors.centerIn: parent; text: "\uf051"; size: Theme.px(12); color: Theme.pillText } }
                }
            }
            Item {
                visible: Media.active
                anchors { left: parent.left; right: parent.right; top: mhead.bottom; topMargin: Theme.px(14) }
                height: Theme.px(30)
                readonly property real frac: Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0
                Rectangle { id: track; anchors { left: parent.left; right: parent.right; top: parent.top } height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.12)
                    Rectangle { height: parent.height; radius: 2; width: parent.width * parent.parent.frac; color: Theme.pillText }
                    Rectangle { x: parent.width * parent.parent.frac - width / 2; anchors.verticalCenter: parent.verticalCenter; width: Theme.px(10); height: width; radius: width / 2; color: Theme.pillText } }
                MouseArea { anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: -Theme.px(6) } height: Theme.px(16)
                    enabled: Media.canSeek; cursorShape: Qt.PointingHandCursor; onClicked: m => Media.seek(m.x / width) }
                Text { anchors { left: parent.left; bottom: parent.bottom } text: Media.fmt(Media.position); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                Text { anchors { right: parent.right; bottom: parent.bottom } text: Media.fmt(Media.length); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }

        // toggles
        Row {
            spacing: Theme.px(8)
            Toggle { glyph: Net.glyph; label: Net.label; on: Net.kind !== ""; onClicked: Net.toggleWifi() }
            Toggle { glyph: Desk.dnd ? "\uf1f6" : "\uf0f3"; label: Desk.dnd ? "Silent" : "Notifs"; on: Desk.dnd; onClicked: Desk.dnd = !Desk.dnd }
            Toggle { glyph: Audio.micMuted ? "\uf131" : "\uf130"; label: Audio.micMuted ? "Mic off" : "Mic"; on: !Audio.micMuted; onClicked: Audio.toggleMic() }
            Toggle { glyph: "\uf293"; label: Net.btOn ? "On" : "Off"; on: Net.btOn; onClicked: Net.toggleBt() }
        }

        // sliders
        Slider { glyph: "\uf025"; value: Audio.volume; onMoved: v => Audio.set(v) }
        Slider { glyph: "\uf130"; value: Audio.micVolume; onMoved: v => Audio.setMic(v) }

        Mixer { visible: Config.s.mixer; width: parent.width }

        // footer: wallpaper + session shortcuts
        Row {
            spacing: Theme.px(8)
            Toggle { glyph: "\uf03e"; label: "Wallpaper"; onClicked: { root.done(); Desk.pickerOpen = true } }
            Toggle { glyph: "\uf00a"; label: "Overview"; onClicked: { root.done(); Desk.overviewOpen = true } }
            Toggle { glyph: "\uf013"; label: "Settings"; onClicked: Desk.pillState = "settings" }
            Toggle { glyph: "\uf011"; label: "Power"; onClicked: { root.done(); Desk.sessionOpen = true } }
        }
        Row {
            spacing: Theme.px(8)
            Toggle { glyph: "\uf001"; label: "What's this?"; onClicked: { root.done(); Recognize.start() } }
            Toggle { glyph: "\uf249"; label: "Notes"; onClicked: Desk.pillState = "notes" }
            Toggle { glyph: "\uf187"; label: "Shelf"; onClicked: Desk.pillState = "shelf" }
            Toggle { glyph: "\uf253"; label: "25m timer"; onClicked: { root.done(); Timers.startTimer(25 * 60000) } }
        }
    }
}
