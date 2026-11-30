import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.components

// Overview: every workspace on the focused monitor as a card of live window thumbnails.
// Click a window to jump to it, click a card to switch to it. Only captures while open.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    readonly property var mon: Hyprland.monitorFor(screen)
    function close() { Desk.overviewOpen = false }
    Component.onCompleted: Hyprland.refreshToplevels()

    // workspaces that live on this monitor (active one always shown, even when empty)
    readonly property var wsList: Hyprland.workspaces.values
        .filter(w => w.id > 0 && w.monitor?.name === screen.name && (w.toplevels.values.length > 0 || w.active))
        .sort((a, b) => a.id - b.id)

    readonly property int cols: Math.max(1, Math.min(wsList.length, 3))
    readonly property real cardW: Math.min(Theme.px(560), (width - Theme.px(160)) / cols - Theme.px(36))
    readonly property real cardH: cardW * screen.height / screen.width
    readonly property real k: cardW / screen.width

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Qt.rgba(0.02, 0.03, 0.07, 0.72)
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: win.close() }
        focus: true
        Keys.onEscapePressed: win.close()
    }

    Flow {
        id: grid
        anchors.centerIn: parent
        width: win.cols * (win.cardW + Theme.px(36))
        spacing: Theme.px(36)
        Repeater {
            model: win.wsList
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                width: win.cardW; height: win.cardH + Theme.px(34)
                // staggered arrival
                opacity: 0; scale: 0.92
                Component.onCompleted: arrive.start()
                SequentialAnimation { id: arrive
                    PauseAnimation { duration: Math.min(card.index, 8) * 18 }
                    ParallelAnimation {
                        NumberAnimation { target: card; property: "opacity"; to: 1; duration: 200 }
                        SpringAnimation { target: card; property: "scale"; to: 1; spring: Motion.panelSpring.spring; damping: Motion.panelSpring.damping; epsilon: 0.002 }
                    }
                }

                Text {
                    text: card.modelData.name
                    color: card.modelData.active ? Theme.primary : Theme.textDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(14); letterSpacing: Theme.px(3) }
                }
                Glass {
                    y: Theme.px(26)
                    width: parent.width; height: win.cardH
                    radius: Theme.px(18)
                    fill: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
                    border.border.color: card.modelData.active ? Theme.primary : Theme.hairline
                    border.border.width: card.modelData.active ? 2 : 1

                    MouseArea { anchors.fill: parent; onClicked: { card.modelData.activate(); win.close() } }

                    Repeater {
                        model: card.modelData.toplevels
                        delegate: Item {
                            id: thumb
                            required property var modelData
                            readonly property var at: modelData.lastIpcObject?.at ?? [0, 0]
                            readonly property var sz: modelData.lastIpcObject?.size ?? [0, 0]
                            x: (at[0] - win.mon.x) * win.k
                            y: (at[1] - win.mon.y) * win.k
                            width: sz[0] * win.k; height: sz[1] * win.k
                            visible: sz[0] > 0
                            ScreencopyView {
                                anchors.fill: parent
                                captureSource: thumb.modelData.wayland
                                live: true
                            }
                            Rectangle { anchors.fill: parent; color: "transparent"; radius: 4; border.width: hover.containsMouse ? 2 : 1; border.color: hover.containsMouse ? Theme.primary : Theme.hairline }
                            MouseArea {
                                id: hover; anchors.fill: parent; hoverEnabled: true
                                onClicked: { thumb.modelData.wayland?.activate(); win.close() }
                            }
                        }
                    }
                }
            }
        }
    }
}
