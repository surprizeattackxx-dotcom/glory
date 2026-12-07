pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Network + Bluetooth status for the pill (nmcli / bluetoothctl), polled lightly.
Singleton {
    id: root
    property string kind: ""          // "ethernet" | "wifi" | ""
    property string name: ""          // connection name / SSID
    property bool wifiOn: false
    property bool btOn: false
    property string vpnReal: ""       // name of an active VPN interface (wg*, tun*, tailscale*, proton*, mullvad*), "" when none
    property string vpnFake: ""       // test hook
    readonly property string vpn: vpnFake || vpnReal
    property bool polling: true

    readonly property string glyph: kind === "wifi" ? "\uf1eb" : kind === "ethernet" ? "\uf0e8" : "\uf127"
    readonly property string label: kind === "ethernet" ? "Wired" : kind === "wifi" ? name : "Offline"

    function splitNm(line) {
        const out = []
        let cur = ""
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length) cur += line[++i]
            else if (line[i] === ":") { out.push(cur); cur = "" }
            else cur += line[i]
        }
        out.push(cur)
        return out
    }
    function refresh() { if (!net.running) net.running = true; if (!bt.running) bt.running = true }
    Timer { interval: 10000; running: root.polling; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }

    Process {
        id: net
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION dev; echo radio:$(nmcli radio wifi); echo vpn:$(ls /sys/class/net 2>/dev/null | grep -E '^(wg|tun|tap|tailscale|proton|mullvad|ppp)' | head -1)"]
        stdout: StdioCollector {
            onStreamFinished: {
                let k = "", n = ""
                for (const l of text.split("\n")) {
                    if (l.startsWith("vpn:")) { root.vpnReal = l.slice(4).trim(); continue }
                    if (l.startsWith("radio:")) { root.wifiOn = l.slice(6).trim() === "enabled"; continue }
                    const [t, s, c] = root.splitNm(l)
                    if (s !== "connected") continue
                    if (t === "wifi" && !k) { k = "wifi"; n = c }
                    else if (t === "ethernet" && !k) { k = "ethernet"; n = c }
                }
                root.kind = k; root.name = n
            }
        }
    }
    Process {
        id: bt
        command: ["sh", "-c", "bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo on || echo off"]
        stdout: StdioCollector { onStreamFinished: root.btOn = text.trim() === "on" }
    }

    function toggleWifi() { Quickshell.execDetached(["nmcli", "radio", "wifi", wifiOn ? "off" : "on"]); wifiOn = !wifiOn; later.restart() }
    function toggleBt() { Quickshell.execDetached(["bluetoothctl", "power", btOn ? "off" : "on"]); btOn = !btOn; later.restart() }
    Timer { id: later; interval: 1500; onTriggered: root.refresh() }

    IpcHandler {
        target: "net"
        function fakevpn(name: string): void { root.vpnFake = name === "off" ? "" : name }       // test hook
        function wifiToggle(): void { root.toggleWifi() }
        function btToggle(): void { root.toggleBt() }
        function refresh(): void { root.refresh() }
        function state(): string {
            return JSON.stringify({ kind: root.kind, name: root.name, label: root.label, vpn: root.vpn, wifiOn: root.wifiOn, btOn: root.btOn })
        }
    }
}
