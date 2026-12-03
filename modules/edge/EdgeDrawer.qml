import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.components
import qs.services

// Hot-edge floating quick-actions drawer on the right edge of work monitors.
// Only intercepts a 5px vertical strip while closed; slides out smoothly on edge bump.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    visible: Config.s.edgeDrawer && !Desk.gameMode
    anchors { right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "glory-edge"

    readonly property real drawerW: Theme.px(52)
    readonly property real drawerH: col.implicitHeight + Theme.px(20)
    implicitWidth: drawerW + Theme.px(18)
    implicitHeight: Math.max(Theme.px(200), drawerH + Theme.px(16))

    property bool open: false
    mask: Region { item: win.open ? drawer : trigger }

    Timer {
        id: closeDelay
        interval: 320
        onTriggered: if (!drawerHov.hovered && !trigHov.hovered) win.open = false
    }

    // Thin 5px edge trigger while closed
    Item {
        id: trigger
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: Theme.px(5); height: Theme.px(140)
        HoverHandler {
            id: trigHov
            onHoveredChanged: {
                if (hovered) { closeDelay.stop(); win.open = true }
                else closeDelay.restart()
            }
        }
    }

    // Full hit area while open
    Item {
        id: hitOpen
        anchors.fill: parent
        HoverHandler {
            id: drawerHov
            onHoveredChanged: {
                if (hovered) closeDelay.stop()
                else closeDelay.restart()
            }
        }
    }

    component EdgeBtn: MouseArea {
        id: eb
        property string glyph: ""
        property bool active: false
        property bool danger: false
        width: Theme.px(36); height: Theme.px(36)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent; radius: Theme.px(10)
            color: eb.active ? Theme.primary
                 : eb.danger ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, eb.containsMouse ? 0.28 : 0.14)
                 : Qt.rgba(1, 1, 1, eb.containsMouse ? 0.14 : 0.05)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Glyph {
            anchors.centerIn: parent
            text: eb.glyph; size: Theme.px(13)
            color: eb.active ? Theme.inkOnPrimary : eb.danger ? Theme.error : Theme.pillText
        }
    }

    Rectangle {
        id: drawer
        width: win.drawerW
        height: win.drawerH
        anchors.verticalCenter: parent.verticalCenter
        x: win.open ? win.width - width - Theme.px(8) : win.width + Theme.px(6)
        opacity: win.open ? 1 : 0
        radius: Theme.panelRadius
        color: Theme.pitchOpen
        border.width: Theme.pillEdgeW
        border.color: Theme.pillEdge
        clip: true
        Behavior on x { NumberAnimation { duration: Motion.ms(190); easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Motion.ms(150) } }

        HoloHud { brackets: false; intensity: 0.55 }

        Column {
            id: col
            anchors.centerIn: parent
            spacing: Theme.px(6)

            EdgeBtn { glyph: "\uf1de"; onClicked: { Desk.pillScreen = win.modelData.name; Desk.pillState = "control"; win.open = false } }
            EdgeBtn { glyph: "\uf108"; onClicked: { Desk.pillScreen = win.modelData.name; Desk.pillState = "monitors"; win.open = false } }
            EdgeBtn { glyph: "\uf030"; onClicked: { win.open = false; Quickshell.execDetached(["sh", Quickshell.shellPath("scripts/shot.sh")]) } }
            EdgeBtn { glyph: Audio.micMuted ? "\uf131" : "\uf130"; danger: Audio.micMuted; onClicked: Audio.toggleMic() }
            EdgeBtn { glyph: Desk.dnd ? "\uf1f6" : "\uf0f3"; active: Desk.dnd; onClicked: Desk.toggleDnd() }
            EdgeBtn { glyph: "\uf0f4"; active: Caffeine.on; onClicked: Caffeine.toggle() }
            EdgeBtn { glyph: "\uf186"; active: NightLight.active; onClicked: NightLight.toggle() }
            EdgeBtn { glyph: "\uf023"; onClicked: { win.open = false; Lock.lock() } }
        }
    }
}
