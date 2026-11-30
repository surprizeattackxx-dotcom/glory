pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Io

// Who is using the mic, the camera or a screen share right now (PipeWire streams).
// Idea: impasto PrivacyService (GPL-3.0); reimplemented on Quickshell.Services.Pipewire.
Singleton {
    id: root

    PwObjectTracker { objects: Pipewire.nodes.values.filter(n => n.isStream) }

    function appOf(n) {
        const p = n.properties ?? {}
        return p["application.name"] || p["application.process.binary"] || p["node.description"] || n.name || "something"
    }
    // our own spectrum capture and Noctalia/cava-style monitors aren't "listening to you"
    function ignored(n) {
        const p = n.properties ?? {}
        const nm = (n.name ?? "") + " " + (p["node.name"] ?? "") + " " + (p["application.name"] ?? "")
        return /glory-wave|cava|noctalia|pavucontrol|peak detect|speech-dispatcher/i.test(nm) || p["stream.capture.sink"] === "true"
    }

    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && !ignored(n))
    readonly property var micApps: uniq(streams.filter(n => (n.properties?.["media.class"] ?? "") === "Stream/Input/Audio").map(appOf))
    readonly property var videoApps: uniq(streams.filter(n => (n.properties?.["media.class"] ?? "") === "Stream/Input/Video").map(appOf))
    readonly property bool mic: micApps.length > 0
    readonly property bool video: videoApps.length > 0
    readonly property bool any: mic || video
    readonly property string summary: [mic ? "mic: " + micApps.join(", ") : "", video ? "camera/screen: " + videoApps.join(", ") : ""].filter(x => x).join("   ·   ")

    IpcHandler {
        target: "privacy"
        function dump(): string {
            return Pipewire.nodes.values.filter(n => n.isStream).map(n => (n.name ?? "") + " | sink=" + n.isSink + " | class=" + (n.properties?.["media.class"] ?? "?") + " | app=" + (n.properties?.["application.name"] ?? "?") + " | ign=" + root.ignored(n)).join("\n")
        }
    }
    function uniq(a) { return a.filter((x, i) => a.indexOf(x) === i) }
}
