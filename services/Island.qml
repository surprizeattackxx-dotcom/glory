pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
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
        return screens.indexOf(f) >= 0 ? f : (screens.find(s => Desk.deck.indexOf(s) >= 0) ?? screens[0] ?? "")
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
    Connections {
        target: Brightness
        function onBumped(v) { root.showOsd("\uf185", "Brightness", Math.min(1, Math.max(0, v))) }
    }

    // Noctalia has its own OSD; optionally silence it while ours is on so volume changes don't show twice
    readonly property bool quietNoctaliaOsd: Config.s.hideNoctaliaOsd && Config.s.osd
    onQuietNoctaliaOsdChanged: if (Desk.hasNoctalia) Quickshell.execDetached([Desk.noctalia, "msg", quietNoctaliaOsd ? "osd-disable" : "osd-enable"])
    Component.onDestruction: if (quietNoctaliaOsd && Desk.hasNoctalia) Quickshell.execDetached([Desk.noctalia, "msg", "osd-enable"])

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

    // ---- splash (device connected, output changed, DND) ----
    readonly property bool _events: Events.ready      // load the event watcher
    property var splashData: ({ glyph: "", title: "", sub: "", tone: "ok", value: -1 })
    property var splashAction: null
    property bool splashOn: false
    Timer { id: splashT; interval: 3200; onTriggered: root.dismissSplash() }
    function splash(glyph, title, sub, tone, value, ms, action) {
        if (!Config.s.splashes) return
        splashData = { glyph: glyph, title: title, sub: sub, tone: tone ?? "ok", value: value ?? -1 }
        splashAction = typeof action === "function" ? action : null
        splashOn = true
        splashT.interval = ms ?? 3200
        splashT.restart()
    }
    function dismissSplash() { splashT.stop(); splashOn = false; splashAction = null }
    function invokeSplash() {
        const fn = splashAction
        dismissSplash()
        if (fn) fn()
    }

    // ---- glance: hover the now-playing module -> player + synced lyrics ----
    property string glanceScreen: ""
    function glance(screen, on) { glanceScreen = on ? screen : (glanceScreen === screen ? "" : glanceScreen) }

    function layer(screen) {
        if (Desk.pillScreen === screen && Desk.pillState !== "") return Desk.pillState
        if (glanceScreen === screen && Media.active) return "glance"
        if (screen !== live) return "rest"
        if (Approvals.current) return "approve"
        if (flashOn) return "done"
        if (Shots.current) return "shot"
        if (Notifs.current) return "notif"
        if (Recognize.showing) return "song"
        if (splashOn) return "splash"
        if (osdOn && Config.s.osdStyle !== "dial") return "osd"
        return "rest"
    }

    IpcHandler {
        target: "island"
        function splash(title: string, sub: string): void { root.splash("\uf11b", title, sub, "ok", 0.8) }
        function glance(screen: string, on: bool): void { root.glance(screen, on) }
        function osd(v: string): void { root.osd = { glyph: "\uf028", label: "Volume", value: parseFloat(v) }; root.osdOn = true; osdT.restart() }
        function flash(title: string): void { root.flash("\uf253", title, "test") }
        function layer(screen: string): string { return root.layer(screen) }
    }
}
