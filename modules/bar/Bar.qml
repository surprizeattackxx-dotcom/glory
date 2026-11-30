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

// The dock-bar: a floating pill at the bottom of a work monitor.
// workspaces as star-dots · running apps that swell under the cursor · tray · volume · clock
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    readonly property int pillH: Theme.px(46)
    readonly property int gap: Theme.px(10)
    property bool cardGrab: true
    readonly property HyprlandMonitor mon: Hyprland.monitorFor(modelData)

    anchors { bottom: true; left: true; right: true }
    implicitHeight: pillH + gap * 2
    exclusiveZone: pillH + gap * 2
    color: "transparent"
    WlrLayershell.namespace: "glory-bar"
    mask: Region { item: pill }

    Glass {
        id: pill
        radius: height / 2
        height: win.pillH
        width: row.implicitWidth + Theme.px(28)
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: win.gap }
        Behavior on width { SpringAnimation { spring: Motion.panelSpring.spring; damping: Motion.panelSpring.damping; epsilon: 0.5 } }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Theme.px(12)

            // launcher
            Hoverable {
                implicitWidth: Theme.px(34); implicitHeight: Theme.px(34)
                onClicked: Desk.launcherOpen = !Desk.launcherOpen
                Glyph { anchors.centerIn: parent; text: "\uf135"; color: Theme.primary; size: Theme.px(20) }
            }
            Divider {}

            // workspaces: star dots, the active one stretches
            Row {
                spacing: Theme.px(8)
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    model: Hyprland.workspaces
                    delegate: MouseArea {
                        id: dot
                        required property var modelData
                        readonly property bool mine: modelData.id > 0 && modelData.monitor?.name === win.modelData.name
                        readonly property bool on: modelData.active
                        visible: mine
                        width: mine ? (on ? Theme.px(30) : Theme.px(12)) : 0
                        height: Theme.px(22)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.activate()
                        Behavior on width { SpringAnimation { spring: Motion.switchSpring.spring; damping: Motion.switchSpring.damping; epsilon: 0.5 } }
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width; height: Theme.px(12); radius: height / 2
                            color: dot.on ? Theme.primary : dot.modelData.toplevels.values.length > 0 ? Theme.textDim : Theme.textFaint
                            Behavior on color { ColorAnimation { duration: Motion.hover } }
                        }
                    }
                }
            }
            Divider {}

            // running apps
            Row {
                id: apps
                spacing: Theme.px(6)
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    model: Hyprland.toplevels
                    delegate: Hoverable {
                        id: app
                        required property var modelData
                        readonly property string appId: modelData.wayland?.appId ?? modelData.lastIpcObject?.class ?? ""
                        readonly property var entry: appId ? DesktopEntries.heuristicLookup(appId) : null
                        readonly property bool here: modelData.monitor?.name === win.modelData.name
                        visible: here
                        width: here ? Theme.px(34) : 0
                        height: Theme.px(34)
                        hoverScale: 1.35
                        onClicked: modelData.wayland?.activate()
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: Theme.px(28)
                            source: Quickshell.iconPath(app.entry?.icon ?? app.appId.toLowerCase(), "application-x-executable")
                        }
                        Rectangle {
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -Theme.px(5) }
                            width: app.modelData.activated ? Theme.px(14) : Theme.px(5); height: Theme.px(3); radius: height / 2
                            color: Theme.primary
                            opacity: app.modelData.activated ? 1 : 0.5
                            Behavior on width { NumberAnimation { duration: Motion.hover } }
                        }
                    }
                }
            }
            Divider { visible: Media.active }
            MediaChip {
                id: chip
                Layout.alignment: Qt.AlignVCenter
                cardOpen: card.visible
                onOpenCard: card.visible = !card.visible
            }
            Divider { visible: tray.count > 0 }

            // tray
            Row {
                id: tray
                readonly property int count: SystemTray.items.values.length
                spacing: Theme.px(8)
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    model: SystemTray.items
                    delegate: Hoverable {
                        id: ti
                        required property var modelData
                        width: Theme.px(26); height: Theme.px(26)
                        hoverScale: 1.25
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: m => {
                            if (m.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate()
                            else if (modelData.hasMenu) modelData.display(win, pill.x + ti.mapToItem(pill, 0, 0).x, pill.y)
                        }
                        IconImage { anchors.centerIn: parent; implicitSize: Theme.px(22); source: ti.modelData.icon }
                    }
                }
            }
            Divider {}

            // volume
            Hoverable {
                implicitWidth: volRow.implicitWidth; implicitHeight: Theme.px(34)
                hoverScale: 1.08
                onClicked: Audio.toggleMute()
                onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.03 : -0.03)
                Row {
                    id: volRow
                    anchors.centerIn: parent
                    spacing: Theme.px(7)
                    Glyph { text: Audio.glyph; size: Theme.px(17); color: Audio.muted ? Theme.error : Theme.text; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: Math.round(Audio.volume * 100)
                        color: Theme.textDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(14) }
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // clock
            SystemClock { id: clk; precision: SystemClock.Minutes }
            Column {
                Layout.alignment: Qt.AlignVCenter
                Text {
                    text: Qt.formatTime(clk.date, "HH:mm")
                    color: Theme.text
                    font { family: Theme.fontDisplay; pixelSize: Theme.px(17); weight: Font.DemiBold }
                }
            }
        }
    }

    PopupWindow {
        id: card
        anchor.item: chip
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.bottom: Theme.px(14)
        anchor.adjustment: PopupAdjustment.Slide
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight
        color: "transparent"
        grabFocus: win.cardGrab
        MediaCard { id: content }
    }

    IpcHandler {
        target: "media-" + win.modelData.name
        function card(): void { card.visible = !card.visible }
        function cardTest(): void { win.cardGrab = false; card.visible = true }
    }
}
