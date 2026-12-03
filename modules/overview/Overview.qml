import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.components

// Overview: every workspace on the focused monitor as a card of live window thumbnails.
// Click a window to jump to it, drag a thumbnail onto another workspace card to move it,
// middle-click to close a window, or click a card background to switch workspaces.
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

    // drag-and-drop state across workspace cards
    property var dragging: null        // { top, addr, fromWs, w, h, title, wayland }
    property real dragX: 0
    property real dragY: 0
    property int hoverWsId: -1

    function updateHoverWs() {
        if (!dragging) { hoverWsId = -1; return }
        for (let i = 0; i < wsCards.count; i++) {
            const c = wsCards.itemAt(i)
            if (!c) continue
            const pt = dragOverlay.mapToItem(c, dragX, dragY)
            if (pt.x >= 0 && pt.x <= c.width && pt.y >= 0 && pt.y <= c.height) {
                hoverWsId = c.modelData.id
                return
            }
        }
        hoverWsId = -1
    }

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

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: grid.top; bottomMargin: Theme.px(18) }
        text: win.dragging ? ("drop onto a workspace to move  " + (win.dragging.title || "window"))
                           : "click to jump  ·  drag between workspaces to move  ·  middle-click closes"
        color: win.dragging ? Theme.primary : Theme.textFaint
        font { family: Theme.fontMono; pixelSize: Theme.px(11) }
    }

    Flow {
        id: grid
        anchors.centerIn: parent
        width: win.cols * (win.cardW + Theme.px(36))
        spacing: Theme.px(36)
        Repeater {
            id: wsCards
            model: win.wsList
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool dropHot: win.dragging !== null && win.hoverWsId === modelData.id && win.dragging.fromWs !== modelData.id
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
                    color: card.dropHot || card.modelData.active ? Theme.primary : Theme.textDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(14); letterSpacing: Theme.px(3) }
                }
                Glass {
                    y: Theme.px(26)
                    width: parent.width; height: win.cardH
                    radius: Theme.px(18)
                    fill: card.dropHot ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.14) : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
                    border.border.color: card.dropHot || card.modelData.active ? Theme.primary : Theme.hairline
                    border.border.width: card.dropHot || card.modelData.active ? 2 : 1

                    MouseArea { anchors.fill: parent; onClicked: { card.modelData.activate(); win.close() } }

                    Repeater {
                        model: card.modelData.toplevels
                        delegate: Item {
                            id: thumb
                            required property var modelData
                            readonly property var at: modelData.lastIpcObject?.at ?? [0, 0]
                            readonly property var sz: modelData.lastIpcObject?.size ?? [0, 0]
                            readonly property bool isDragged: win.dragging !== null && win.dragging.top === modelData
                            x: (at[0] - (win.mon?.x ?? 0)) * win.k
                            y: (at[1] - (win.mon?.y ?? 0)) * win.k
                            width: sz[0] * win.k; height: sz[1] * win.k
                            visible: sz[0] > 0
                            opacity: isDragged ? 0.25 : 1

                            ScreencopyView {
                                anchors.fill: parent
                                captureSource: thumb.modelData.wayland
                                live: true
                            }
                            Rectangle {
                                anchors.fill: parent; color: "transparent"; radius: 4
                                border.width: hover.containsMouse ? 2 : 1
                                border.color: hover.containsMouse ? Theme.primary : Theme.hairline
                            }
                            Rectangle {
                                visible: hover.containsMouse && !win.dragging
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.px(4) }
                                height: Theme.px(20); radius: Theme.px(5); color: Qt.rgba(0, 0, 0, 0.72)
                                Text { anchors { fill: parent; leftMargin: Theme.px(6); rightMargin: Theme.px(6) }
                                    verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                                    text: thumb.modelData.title ?? ""; color: Theme.pillText
                                    font { family: Theme.fontMono; pixelSize: Theme.px(9.5) } }
                            }
                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                property real pressX: 0
                                property real pressY: 0
                                property bool moved: false
                                onPressed: m => {
                                    if (m.button === Qt.MiddleButton) return
                                    pressX = m.x; pressY = m.y; moved = false
                                }
                                onPositionChanged: m => {
                                    if (!(m.buttons & Qt.LeftButton)) return
                                    if (!moved && Math.hypot(m.x - pressX, m.y - pressY) > Theme.px(8)) {
                                        moved = true
                                        const addr = thumb.modelData.lastIpcObject?.address ?? ""
                                        if (addr) {
                                            win.dragging = {
                                                top: thumb.modelData, addr: addr, fromWs: card.modelData.id,
                                                w: thumb.width, h: thumb.height, title: thumb.modelData.title ?? "",
                                                wayland: thumb.modelData.wayland
                                            }
                                        }
                                    }
                                    if (moved && win.dragging) {
                                        const p = thumb.mapToItem(dragOverlay, m.x, m.y)
                                        win.dragX = p.x; win.dragY = p.y
                                        win.updateHoverWs()
                                    }
                                }
                                onReleased: m => {
                                    if (m.button === Qt.MiddleButton) {
                                        const addr = thumb.modelData.lastIpcObject?.address ?? ""
                                        if (addr) {
                                            Hyprland.dispatch("hl.dsp.window.close({ window = 'address:" + addr + "' })")
                                            Hyprland.refreshToplevels()
                                        }
                                        return
                                    }
                                    if (moved && win.dragging) {
                                        if (win.hoverWsId > 0 && win.hoverWsId !== win.dragging.fromWs) {
                                            Hyprland.dispatch("hl.dsp.window.move({ workspace = " + win.hoverWsId + ", silent = true, window = 'address:" + win.dragging.addr + "' })")
                                            Hyprland.refreshToplevels()
                                        }
                                        win.dragging = null; win.hoverWsId = -1
                                    } else {
                                        thumb.modelData.wayland?.activate()
                                        win.close()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: dragOverlay
        anchors.fill: parent
        z: 100
        Item {
            visible: win.dragging !== null
            width: win.dragging ? win.dragging.w : 0
            height: win.dragging ? win.dragging.h : 0
            x: win.dragX - width / 2
            y: win.dragY - height / 2
            scale: 1.04
            ScreencopyView {
                anchors.fill: parent
                captureSource: win.dragging ? win.dragging.wayland : null
                live: true
            }
            Rectangle { anchors.fill: parent; color: "transparent"; radius: 4; border.width: 2; border.color: Theme.primary }
        }
    }
}
