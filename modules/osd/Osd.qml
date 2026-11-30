import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services

// Volume OSD: a small pill above the dock on the monitor with focus.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.px(260)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}                       // never steals a click
    visible: card.opacity > 0.01

    property real vol: Audio.volume
    property bool muted: Audio.muted
    Connections { target: Audio; function onBumped() { hide.restart(); card.opacity = 1; card.lift = 0 } }
    Timer { id: hide; interval: 1400; onTriggered: { card.opacity = 0; card.lift = Theme.px(14) } }

    Glass {
        id: card
        property real lift: Theme.px(14)
        width: Theme.px(340); height: Theme.px(64)
        radius: height / 2
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(150) - lift }
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on lift { SpringAnimation { spring: Motion.toastSpring.spring; damping: Motion.toastSpring.damping; epsilon: 0.1 } }

        Row {
            anchors.centerIn: parent
            spacing: Theme.px(16)
            Glyph { anchors.verticalCenter: parent.verticalCenter; text: Audio.glyph; size: Theme.px(22); color: win.muted ? Theme.error : Theme.primary; width: Theme.px(26) }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(200); height: Theme.px(8); radius: height / 2; color: Theme.hairline
                Rectangle {
                    height: parent.height; radius: height / 2
                    color: win.muted ? Theme.error : Theme.primary
                    width: parent.width * Math.min(1, win.vol / 1.0)
                    Behavior on width { NumberAnimation { duration: 90 } }
                }
            }
            Text { anchors.verticalCenter: parent.verticalCenter; width: Theme.px(40); text: Math.round(win.vol * 100); color: Theme.text; font { family: Theme.fontMono; pixelSize: Theme.px(16) } }
        }
    }
}
