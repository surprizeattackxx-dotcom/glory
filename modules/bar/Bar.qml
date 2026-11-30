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

// The dock-bar: a tab growing out of the bottom edge of a work monitor, its
// contents in pill groups (look borrowed from shiori-shell / quickshell-dots).
// launcher · workspaces · running apps · media · tray · volume · clock
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    readonly property int pillH: Theme.px(48)
    readonly property int gap: 0
    property bool cardGrab: true
    readonly property HyprlandMonitor mon: Hyprland.monitorFor(modelData)

    anchors { bottom: true; left: true; right: true }
    implicitHeight: pillH
    exclusiveZone: pillH
    color: "transparent"
    WlrLayershell.namespace: "glory-bar"
    mask: Region { item: pill }

    EdgeTab {
        id: pill
        edge: "bottom"
        height: win.pillH
        width: row.implicitWidth + Theme.px(24) + ear * 2
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        Behavior on width { SpringAnimation { spring: Motion.panelSpring.spring; damping: Motion.panelSpring.damping; epsilon: 0.5 } }

        RowLayout {
            id: row
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Theme.px(1)
            spacing: Theme.px(8)

            // launcher
            Hoverable {
                implicitWidth: Theme.px(34); implicitHeight: Theme.px(34)
                hoverScale: 1.1
                onClicked: Desk.launcherOpen = !Desk.launcherOpen
                Rectangle { anchors.fill: parent; radius: height / 2; color: parent.containsMouse ? Theme.pillHi : Theme.pill }
                Glyph { anchors.centerIn: parent; text: "\uf135"; color: Theme.primary; size: Theme.px(17) }
            }

            // workspaces: dots, the active one a filled accent pill
            Pill {
                Layout.alignment: Qt.AlignVCenter
                spacing: Theme.px(7)
                Repeater {
                    model: Hyprland.workspaces
                    delegate: MouseArea {
                        id: dot
                        required property var modelData
                        readonly property bool mine: modelData.id > 0 && modelData.monitor?.name === win.modelData.name
                        readonly property bool on: modelData.active
                        visible: mine
                        width: mine ? (on ? Theme.px(24) : Theme.px(9)) : 0
                        height: Theme.px(20)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.activate()
                        Behavior on width { SpringAnimation { spring: Motion.switchSpring.spring; damping: Motion.switchSpring.damping; epsilon: 0.5 } }
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width; height: Theme.px(9); radius: height / 2
                            color: dot.on ? Theme.primary : dot.modelData.toplevels.values.length > 0 ? Theme.textDim : Theme.textFaint
                            Behavior on color { ColorAnimation { duration: Motion.hover } }
                        }
                    }
                }
            }

            // running apps
            Pill {
                visible: apps.shown > 0
                Layout.alignment: Qt.AlignVCenter
                pad: Theme.px(8)
                Row {
                id: apps
                property int shown: 0
                spacing: Theme.px(4)
                Repeater {
                    id: appRep
                    model: Hyprland.toplevels
                    onItemAdded: apps.recount()
                    onItemRemoved: apps.recount()
                    delegate: Hoverable {
                        id: app
                        required property var modelData
                        readonly property string appId: modelData.wayland?.appId ?? modelData.lastIpcObject?.class ?? ""
                        readonly property var entry: appId ? DesktopEntries.heuristicLookup(appId) : null
                        readonly property bool here: modelData.monitor?.name === win.modelData.name
                        onHereChanged: apps.recount()
                        visible: here
                        width: here ? Theme.px(30) : 0
                        height: Theme.px(30)
                        hoverScale: 1.25
                        onClicked: modelData.wayland?.activate()
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: Theme.px(22)
                            source: Quickshell.iconPath(app.entry?.icon ?? app.appId.toLowerCase(), "application-x-executable")
                        }
                        Rectangle {
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -Theme.px(1) }
                            width: app.modelData.activated ? Theme.px(10) : Theme.px(4); height: Theme.px(2); radius: height / 2
                            color: Theme.primary
                            opacity: app.modelData.activated ? 1 : 0.45
                            Behavior on width { NumberAnimation { duration: Motion.hover } }
                        }
                    }
                }
                function recount() {
                    let n = 0
                    for (let i = 0; i < appRep.count; i++) if (appRep.itemAt(i)?.here) n++
                    shown = n
                }
                }
            }
            MediaChip {
                id: chip
                Layout.alignment: Qt.AlignVCenter
                cardOpen: card.visible
                onOpenCard: card.visible = !card.visible
            }

            // tray
            Pill {
                visible: tray.count > 0
                Layout.alignment: Qt.AlignVCenter
                Row {
                id: tray
                readonly property int count: SystemTray.items.values.length
                spacing: Theme.px(8)
                Repeater {
                    model: SystemTray.items
                    delegate: Hoverable {
                        id: ti
                        required property var modelData
                        width: Theme.px(22); height: Theme.px(22)
                        hoverScale: 1.2
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: m => {
                            if (m.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate()
                            else if (modelData.hasMenu) modelData.display(win, pill.x + ti.mapToItem(pill, 0, 0).x, pill.y)
                        }
                        IconImage { anchors.centerIn: parent; implicitSize: Theme.px(18); source: ti.modelData.icon }
                    }
                }
                }
            }

            // volume + clock share one pill, like a status cluster
            Pill {
                Layout.alignment: Qt.AlignVCenter
                spacing: Theme.px(12)
                Hoverable {
                    width: volRow.implicitWidth; height: Theme.px(30)
                    hoverScale: 1.06
                    onClicked: Audio.toggleMute()
                    onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.03 : -0.03)
                    Row {
                        id: volRow
                        anchors.centerIn: parent
                        spacing: Theme.px(6)
                        Glyph { text: Audio.glyph; size: Theme.px(15); color: Audio.muted ? Theme.error : Theme.textDim; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: Math.round(Audio.volume * 100)
                            color: Theme.textDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
                Rectangle { width: 1; height: Theme.px(16); color: Theme.hairline; anchors.verticalCenter: parent.verticalCenter }
                SystemClock { id: clk; precision: SystemClock.Minutes }
                Row {
                    spacing: Theme.px(6)
                    anchors.verticalCenter: parent.verticalCenter
                    Glyph { text: "\uf133"; size: Theme.px(13); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: Qt.formatTime(clk.date, "HH:mm")
                        color: Theme.text
                        font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Medium }
                        anchors.verticalCenter: parent.verticalCenter
                    }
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
