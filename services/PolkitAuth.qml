pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import qs.core

// GLORY as the polkit agent: the "enter your password" prompt for pkexec / admin actions. Only registers when Settings
// → Config "ownPolkit" is on (Noctalia's `polkit_agent` must be false, only one agent per session: scripts/cutover.sh).
Singleton {
    id: root
    readonly property bool own: Config.s.ownPolkit
    property var flow: null
    readonly property bool active: flow !== null && !flow.isCompleted
    property string error: ""

    function begin(f) {
        error = ""
        flow = f
        Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
        Desk.pillState = "auth"
    }
    function submit(text) { error = ""; if (flow) flow.submit(text) }
    function cancel() { if (flow && !flow.isCompleted) flow.cancelAuthenticationRequest() }
    function finish() { if (Desk.pillState === "auth") Desk.pillState = "" }

    LazyLoader {
        active: root.own
        PolkitAgent {
            onAuthenticationRequestStarted: root.begin(flow)
        }
    }
    Connections {
        target: root.flow
        function onAuthenticationFailed() { root.error = "That didn't work, try again" }
        function onAuthenticationSucceeded() { root.finish() }
        function onAuthenticationRequestCancelled() { root.finish() }
        function onIsCompletedChanged() { if (root.flow?.isCompleted) root.finish() }
    }
    // closing the panel any other way (click outside, Escape elsewhere) refuses the request instead of leaving it hanging
    Connections {
        target: Desk
        function onPillStateChanged() { if (Desk.pillState !== "auth" && root.active) root.cancel() }
    }

    IpcHandler {
        target: "polkit"
        function cancel(): void { root.cancel() }
        function state(): string { return JSON.stringify({ own: root.own, active: root.active, message: root.flow?.message ?? "", error: root.error }) }
    }
}
