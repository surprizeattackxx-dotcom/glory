//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "modules/viewport"

ShellRoot {
    id: root

    // 1280x720 virtual output is not part of the desk
    readonly property var desk: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")

    Variants {
        model: root.desk
        Viewport {}
    }

    IpcHandler {
        target: "scene"
        function hour(h: real): void { Scene.hourOverride = h }
        function live(): void { Scene.hourOverride = -1 }
        function pause(): void { Scene.running = false }
        function resume(): void { Scene.running = true }
    }
}
