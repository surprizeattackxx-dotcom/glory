import QtQuick
import qs.core
import qs.components
import qs.services

// TV remote panel inside the pill (ADB over Wi-Fi to the Hisense TV).
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(440)
    implicitHeight: col.implicitHeight + Theme.px(28)
    Keys.onEscapePressed: done()
    onActiveChanged: if (active) { TvRemote.refresh(); forceActiveFocus() }

    component Tile: Rectangle {
        radius: Theme.skin === "block" ? Theme.px(8) : Theme.px(14)
        color: Theme.pitchCard
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.05)
    }
    component Btn: MouseArea {
        id: b
        property string glyph: ""
        property string text: ""
        property bool on: false
        implicitWidth: br.implicitWidth + Theme.px(20)
        implicitHeight: Theme.px(32)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: b.on ? Theme.primary : Qt.rgba(1, 1, 1, b.containsMouse ? 0.14 : 0.07)
            scale: b.pressed ? 0.94 : 1
            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on scale { NumberAnimation { duration: 80 } }
        }
        Row {
            id: br
            anchors.centerIn: parent
            spacing: Theme.px(6)
            Glyph { visible: b.glyph !== ""; text: b.glyph; size: Theme.px(12)
                color: b.on ? Theme.inkOnPrimary : Theme.pillText; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: b.text !== ""; text: b.text
                color: b.on ? Theme.inkOnPrimary : Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold } }
        }
    }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(14) }
        spacing: Theme.px(10)

        // ---- header + power ----
        Row {
            width: parent.width
            spacing: Theme.px(8)
            Column {
                width: parent.width - pwrBtn.width - refBtn.width - Theme.px(16)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(2)
                Row {
                    spacing: Theme.px(7)
                    Rectangle {
                        width: Theme.px(8); height: width; radius: width / 2; anchors.verticalCenter: parent.verticalCenter
                        color: !TvRemote.known ? Theme.pillDim : !TvRemote.reachable ? Theme.error : TvRemote.awake ? "#7fd18b" : "#ffd166"
                    }
                    Text {
                        text: "TV Remote"
                        color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold }
                    }
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: !TvRemote.known ? "Connecting…"
                        : !TvRemote.reachable ? "Offline  ·  " + TvRemote.addr
                        : TvRemote.awake ? (TvRemote.hdmiOn && TvRemote.hdmi > 0 ? "Awake · HDMI " + TvRemote.hdmi : (TvRemote.app || "Awake"))
                        : "Asleep"
                    color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                }
            }
            Btn {
                id: refBtn
                glyph: "\uf021"
                implicitWidth: Theme.px(34)
                anchors.verticalCenter: parent.verticalCenter
                onClicked: TvRemote.refresh()
            }
            Btn {
                id: pwrBtn
                glyph: "\uf011"
                text: TvRemote.awake ? "Sleep" : "Wake"
                on: TvRemote.reachable && TvRemote.awake
                anchors.verticalCenter: parent.verticalCenter
                onClicked: TvRemote.togglePower()
            }
        }

        // ---- HDMI inputs ----
        Tile {
            width: parent.width; height: Theme.px(52)
            Row {
                anchors.centerIn: parent
                spacing: Theme.px(8)
                Text { text: "INPUT"; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: Theme.px(10); letterSpacing: Theme.px(1.5) } }
                Repeater {
                    model: [1, 2, 3]
                    delegate: Btn {
                        required property int modelData
                        text: "HDMI " + modelData
                        on: TvRemote.hdmiOn && TvRemote.hdmi === modelData
                        onClicked: TvRemote.input(modelData)
                    }
                }
            }
        }

        // ---- volume ----
        Tile {
            width: parent.width; height: Theme.px(52)
            Row {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.px(12) }
                spacing: Theme.px(8)
                Btn { glyph: "\uf6a9"; implicitWidth: Theme.px(34); onClicked: TvRemote.mute() }
                Btn { glyph: "\uf068"; implicitWidth: Theme.px(34); onClicked: TvRemote.volDown() }
                Item {
                    width: parent.width - Theme.px(164); height: Theme.px(28)
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property real frac: TvRemote.volumeMax > 0 ? TvRemote.volume / TvRemote.volumeMax : 0
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        height: Theme.px(5); radius: height / 2; color: Qt.rgba(1, 1, 1, 0.12)
                        Rectangle { height: parent.height; radius: parent.radius; width: parent.width * parent.parent.frac; color: Theme.primary }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: m => TvRemote.setVolume(Math.round((m.x / width) * TvRemote.volumeMax))
                    }
                }
                Text {
                    width: Theme.px(28); horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    text: TvRemote.volume; color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold }
                }
                Btn { glyph: "\uf067"; implicitWidth: Theme.px(34); onClicked: TvRemote.volUp() }
            }
        }

        // ---- D-pad + media ----
        Tile {
            width: parent.width; height: Theme.px(126)
            Row {
                anchors.centerIn: parent
                spacing: Theme.px(22)
                Grid {
                    columns: 3; rowSpacing: Theme.px(4); columnSpacing: Theme.px(4)
                    anchors.verticalCenter: parent.verticalCenter
                    Item { width: Theme.px(32); height: Theme.px(32) }
                    Btn { glyph: "\uf077"; implicitWidth: Theme.px(32); onClicked: TvRemote.key(19) }   // UP
                    Item { width: Theme.px(32); height: Theme.px(32) }
                    Btn { glyph: "\uf053"; implicitWidth: Theme.px(32); onClicked: TvRemote.key(21) }   // LEFT
                    Btn { text: "OK"; implicitWidth: Theme.px(36); on: true; onClicked: TvRemote.key(23) } // CENTER
                    Btn { glyph: "\uf054"; implicitWidth: Theme.px(32); onClicked: TvRemote.key(22) }   // RIGHT
                    Item { width: Theme.px(32); height: Theme.px(32) }
                    Btn { glyph: "\uf078"; implicitWidth: Theme.px(32); onClicked: TvRemote.key(20) }   // DOWN
                    Item { width: Theme.px(32); height: Theme.px(32) }
                }
                Column {
                    spacing: Theme.px(6)
                    anchors.verticalCenter: parent.verticalCenter
                    Btn { glyph: "\uf060"; text: "Back"; implicitWidth: Theme.px(96); onClicked: TvRemote.key(4) }
                    Btn { glyph: "\uf015"; text: "Home"; implicitWidth: Theme.px(96); onClicked: TvRemote.key(3) }
                    Btn { glyph: "\uf04b"; text: "Play"; implicitWidth: Theme.px(96); onClicked: TvRemote.key(85) }
                }
            }
        }
    }
}
