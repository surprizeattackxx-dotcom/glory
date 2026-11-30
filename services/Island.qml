pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core

// Which layer each pill shows (idea: impasto IslandState, GPL-3.0; reimplemented).
// Ranked: open panel > agent approval > "done" flash > OSD > rest.
// Only the pill on the focused monitor shows transients; the others stay at rest.
// Transient OSDs that arrive while a panel is open are dropped.
Singleton {
    id: root

    readonly property var screens: Array.from(Config.s.pillScreens)
    readonly property string live: {
        const f = Hyprland.focusedMonitor?.name ?? ""
        return screens.indexOf(f) >= 0 ? f : (screens.indexOf("DP-2") >= 0 ? "DP-2" : screens[0] ?? "")
    }

    // don't flash an OSD for the volume restore at start-up
    property bool ready: false
    Timer { running: true; interval: 3000; onTriggered: root.ready = true }

    // ---- OSD ----
    property var osd: ({ glyph: "", label: "", value: -1 })
    property bool osdOn: false
    Timer { id: osdT; interval: Config.s.osdMs; onTriggered: root.osdOn = false }
    function showOsd(glyph, label, value) {
        if (!ready || !Config.s.osd || Desk.pillState !== "") return
        osd = { glyph: glyph, label: label, value: value }
        osdOn = true
        osdT.restart()
    }
    Connections {
        target: Audio
        function onBumped(v, m) { root.showOsd(Audio.glyph, m ? "Muted" : "Volume", m ? 0 : Math.min(1, v)) }
        function onMicMutedChanged() { root.showOsd(Audio.micMuted ? "\uf131" : "\uf130", Audio.micMuted ? "Mic off" : "Mic on", -1) }
    }

    // ---- done flash (timer finished etc.) ----
    property var flashData: ({ glyph: "", title: "", sub: "" })
    property bool flashOn: false
    Timer { id: flashT; interval: 8000; onTriggered: root.flashOn = false }
    function flash(glyph, title, sub) {
        flashData = { glyph: glyph, title: title, sub: sub }
        flashOn = true
        flashT.restart()
    }
    function dismissFlash() { flashOn = false }

    function layer(screen) {
        if (Desk.pillScreen === screen && Desk.pillState !== "") return Desk.pillState
        if (screen !== live) return "rest"
        if (Approvals.current) return "approve"
        if (flashOn) return "done"
        if (osdOn) return "osd"
        return "rest"
    }
}
