pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// KDE Connect phone integration: polls reachability + battery, click to ring/ping, right-click to push clipboard.
Singleton {
    id: root

    property string deviceId: ""
    property string name: ""
    property bool reachable: false
    property int battery: -1
    property bool charging: false
    readonly property bool hasDevice: deviceId !== ""

    Process {
        id: pollP
        command: ["python3", Quickshell.shellPath("scripts/sysprobe.py"), "phone"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    root.deviceId = j.id ?? ""
                    root.name = j.name ?? ""
                    root.reachable = j.reachable === true
                    root.battery = typeof j.battery === "number" ? j.battery : -1
                    root.charging = j.charging === true
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 20000
        running: Config.s.showPhone
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    function refresh() {
        if (!pollP.running) pollP.running = true
    }

    function ping() {
        if (!deviceId || !reachable) {
            Island.splash("\uf10b", name || "Phone", "not reachable", "warn", -1, 2200)
            return
        }
        Quickshell.execDetached(["qdbus6", "org.kde.kdeconnect", "/modules/kdeconnect/devices/" + deviceId + "/findmyphone", "org.kde.kdeconnect.device.findmyphone.ring"])
        Island.splash("\uf10b", "Pinging " + (name || "phone"), "find my phone", "ok", -1, 2200)
    }

    function sendClip() {
        if (!deviceId || !reachable) {
            Island.splash("\uf10b", name || "Phone", "not reachable", "warn", -1, 2200)
            return
        }
        const clip = Clipboard.history.length > 0 ? Clipboard.history[0].value : ""
        if (clip) {
            Quickshell.execDetached(["qdbus6", "org.kde.kdeconnect", "/modules/kdeconnect/devices/" + deviceId + "/share", "org.kde.kdeconnect.device.share.shareText", clip])
            Island.splash("\uf0ea", "Sent to " + (name || "phone"), clip.length > 40 ? clip.slice(0, 37) + "…" : clip, "ok", -1, 2200)
            return
        }
        Quickshell.execDetached(["sh", "-c", "t=$(wl-paste -n 2>/dev/null); [ -n \"$t\" ] && qdbus6 org.kde.kdeconnect /modules/kdeconnect/devices/" + deviceId + "/share org.kde.kdeconnect.device.share.shareText \"$t\""])
        Island.splash("\uf0ea", "Sent clipboard", name || "phone", "ok", -1, 2200)
    }

    IpcHandler {
        target: "phone"
        function refresh(): void { root.refresh() }
        function ping(): void { root.ping() }
        function clipboard(): void { root.sendClip() }
        function state(): string {
            return JSON.stringify({ id: root.deviceId, name: root.name, reachable: root.reachable, battery: root.battery, charging: root.charging })
        }
    }
}
