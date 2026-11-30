import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// The pill (look after ChillPill-Shell, GPL-3.0, by LUCKYS1NGHH): one near-black
// pill that IS the bar, and morphs in place into Spotlight or the Control Center.
// Sits at the bottom edge here because Noctalia still owns the top of the work monitors.
//   left click on the pill: control center · Desk.launcherOpen: spotlight · Esc / click outside: back
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    readonly property bool here: Desk.pillScreen === modelData.name
    readonly property string mode: here ? Desk.pillState : ""
    readonly property bool open: mode !== ""

    readonly property int barH: Theme.px(38)
    readonly property int edgeGap: Theme.px(10)
    readonly property int maxH: Theme.px(560)

    anchors { bottom: true; left: true; right: true }
    implicitHeight: maxH + edgeGap
    exclusiveZone: barH + edgeGap * 2
    color: "transparent"
    WlrLayershell.namespace: "glory-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // clicks outside the pill go through; while open, the whole strip catches them to close
    mask: Region { item: win.open ? catcher : pill }

    function close() { Desk.pillState = ""; Desk.launcherOpen = false }

    MouseArea { id: catcher; anchors.fill: parent; enabled: win.open; onClicked: win.close() }

    // ---- the pill ----------------------------------------------------------
    readonly property real wantW: mode === "spotlight" ? Theme.px(520)
                                : mode === "control" ? Theme.px(460)
                                : bar.implicitWidth + Theme.px(18)
    readonly property real wantH: mode === "spotlight" ? spot.implicitHeight
                                : mode === "control" ? cc.implicitHeight
                                : barH

    Rectangle {
        id: pill
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: win.edgeGap }
        width: win.wantW
        height: win.wantH
        radius: win.open ? Theme.px(22) : height / 2
        color: Theme.pitch
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.07)
        clip: true
        Behavior on width { SpringAnimation { spring: Motion.islandSpring.spring; damping: Motion.islandSpring.damping; epsilon: 0.5 } }
        Behavior on height { SpringAnimation { spring: Motion.islandSpring.spring; damping: Motion.islandSpring.damping; epsilon: 0.5 } }
        Behavior on radius { NumberAnimation { duration: 160 } }

        // left click anywhere on the collapsed pill (not on a module) opens the control center
        MouseArea {
            anchors.fill: parent
            enabled: !win.open
            acceptedButtons: Qt.LeftButton
            onClicked: { Desk.pillScreen = win.modelData.name; Desk.pillState = "control" }
        }

        PillBar {
            id: bar
            anchors.centerIn: parent
            screenName: win.modelData.name
            opacity: win.open ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        Spotlight {
            id: spot
            width: Theme.px(520)
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "spotlight"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }

        ControlCenter {
            id: cc
            width: Theme.px(460)
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: win.mode === "control"
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onDone: win.close()
        }
    }
}
