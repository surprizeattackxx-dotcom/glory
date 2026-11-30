import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services

// While Focus is on, every screen except the one you're on goes dark. Clicks pass straight through.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    readonly property bool here: Hyprland.focusedMonitor?.name === modelData.name
    readonly property bool want: Focus.active && Config.s.focusDim && !here
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    visible: dim.opacity > 0.01
    WlrLayershell.namespace: "glory-focus"
    WlrLayershell.layer: WlrLayer.Overlay
    Rectangle {
        id: dim
        anchors.fill: parent
        color: "black"
        opacity: win.want ? 0.62 : 0
        Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }
    }
}
