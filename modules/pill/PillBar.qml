import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Collapsed pill contents: numbered workspaces · volume · network · media · tray · clock,
// plain text modules with small glyphs, ChillPill-style.
Row {
    id: root
    required property string screenName
    spacing: Theme.px(16)

    component Mod: Row {
        property alias glyph: g.text
        property alias label: t.text
        property color tint: Theme.pillText
        spacing: Theme.px(6)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Glyph { id: g; size: Theme.px(12); color: parent.tint; anchors.verticalCenter: parent.verticalCenter }
        Text { id: t; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(12) }
            anchors.verticalCenter: parent.verticalCenter }
    }

    // workspaces: numbered circles
    Row {
        spacing: Theme.px(6)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: Hyprland.workspaces
            delegate: MouseArea {
                id: ws
                required property var modelData
                readonly property bool mine: modelData.id > 0 && modelData.monitor?.name === root.screenName
                visible: mine
                width: mine ? Theme.px(22) : 0; height: Theme.px(22)
                cursorShape: Qt.PointingHandCursor
                onClicked: modelData.activate()
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: ws.modelData.active ? Theme.pillText : Qt.rgba(1, 1, 1, ws.containsMouse ? 0.16 : 0.09)
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }
                hoverEnabled: true
                Text {
                    anchors.centerIn: parent
                    // workspaces 11-15 / 21-25 live on other monitors: show the last digit
                    text: ws.modelData.id % 10 === 0 ? 10 : ws.modelData.id % 10
                    color: ws.modelData.active ? Theme.pitch : Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold }
                }
            }
        }
    }

    MouseArea {
        width: vol.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: Audio.toggleMute()
        onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.03 : -0.03)
        Mod { id: vol; glyph: Audio.glyph; label: Audio.muted ? "muted" : Math.round(Audio.volume * 100) + "%"
            tint: Audio.muted ? Theme.error : Theme.pillText }
    }

    Mod { glyph: Net.glyph; label: Net.label; tint: Theme.primary }

    MouseArea {
        visible: Media.active
        width: visible ? media.implicitWidth : 0; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: Media.toggle()
        Mod {
            id: media
            glyph: Media.playing ? "\uf001" : "\uf04c"
            tint: Theme.primary
            label: {
                const s = Media.title + (Media.artist ? " · " + Media.artist : "")
                return s.length > 30 ? s.slice(0, 29) + "…" : s
            }
        }
    }

    Row {
        visible: SystemTray.items.values.length > 0
        spacing: Theme.px(8)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: SystemTray.items
            delegate: MouseArea {
                id: ti
                required property var modelData
                width: Theme.px(16); height: Theme.px(16)
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    if (m.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate()
                    else if (modelData.hasMenu) modelData.display(QsWindow.window, ti.mapToItem(null, 0, 0).x, ti.mapToItem(null, 0, 0).y - Theme.px(8))
                }
                IconImage { anchors.fill: parent; source: ti.modelData.icon }
            }
        }
    }

    SystemClock { id: clk; precision: SystemClock.Minutes }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatTime(clk.date, "h:mm AP")
        color: Theme.pillText
        font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium }
    }
}
