import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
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
            onStatsHover: (on, item) => { statsCard.anchorItem = item; statsCard.visible = on && !win.open }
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

    // hover card for the stats module: full numbers, temps, RAM, weather
    IpcHandler {
        target: "pill-" + win.modelData.name
        function stats(on: bool): void { statsCard.anchorItem = null; statsCard.visible = on }
    }
    PopupWindow {
        id: statsCard
        property Item anchorItem: null
        visible: false
        anchor.item: anchorItem ?? pill
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -Theme.px(12)
        anchor.adjustment: PopupAdjustment.Slide
        implicitWidth: Theme.px(250)
        implicitHeight: statsCol.implicitHeight + Theme.px(28)
        color: "transparent"

        component Line: Item {
            property string k: ""
            property string v: ""
            property real frac: -1
            property color tint: Theme.pillText
            width: statsCol.width; height: frac >= 0 ? Theme.px(30) : Theme.px(18)
            Text { text: parent.k; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            Text { anchors.right: parent.right; text: parent.v; color: parent.tint; font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium } }
            Rectangle {
                visible: parent.frac >= 0
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Theme.px(6) }
                height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.10)
                Rectangle { height: parent.height; radius: 2; width: parent.width * Math.max(0, Math.min(1, parent.parent.frac)); color: parent.parent.tint
                    Behavior on width { NumberAnimation { duration: 300 } } }
            }
        }
        function heat(t) { return t >= 85 ? Theme.error : t >= 72 ? Theme.warn : Theme.pillText }

        Rectangle {
            anchors.fill: parent
            radius: Theme.px(16)
            color: Theme.pitch
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.07)
            Column {
                id: statsCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(14) }
                spacing: Theme.px(4)
                Line { k: "CPU  " + Math.round(Stats.cpuTemp) + "°C"; v: Math.round(Stats.cpu * 100) + "%"; frac: Stats.cpu; tint: statsCard.heat(Stats.cpuTemp) }
                Line { k: "GPU  " + Math.round(Stats.gpuTemp) + "°C"; v: Math.round(Stats.gpu * 100) + "%"; frac: Stats.gpu; tint: statsCard.heat(Stats.gpuTemp) }
                Line { k: "VRAM"; v: (Stats.vramUsed / 1024).toFixed(1) + " / " + (Stats.vramTotal / 1024).toFixed(0) + " GB"; frac: Stats.vram
                    tint: Stats.vram >= 0.9 ? Theme.error : Stats.vram >= 0.75 ? Theme.warn : Theme.pillText }
                Line { k: "RAM"; v: Stats.ramUsedGb.toFixed(1) + " / " + Stats.ramTotalGb.toFixed(0) + " GB"; frac: Stats.ram }
                Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                Item { width: 1; height: Theme.px(4) }
                Line { visible: Stats.hasWeather; k: Stats.place + "  " + Stats.weatherText(Stats.code); v: Math.round(Stats.tempF) + "°F" }
                Line { visible: Stats.hasWeather; k: "feels " + Math.round(Stats.feelsF) + "°"; v: "H " + Math.round(Stats.hiF) + "°  L " + Math.round(Stats.loF) + "°"; tint: Theme.pillDim }
            }
        }
    }
}
