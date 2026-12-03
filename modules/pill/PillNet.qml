import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import qs.core
import qs.components
import qs.services

// Network + Bluetooth in one panel. Wired link on top (device, address, speed); Wi-Fi shows only when this
// machine has a wireless adapter (scan + connect to saved networks); Bluetooth lists paired devices, click to connect.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(600)
    implicitHeight: Theme.px(430)
    Keys.onEscapePressed: done()

    property var links: []          // [{ dev, type, state, conn, ip, speed }]
    property var wifi: []           // [{ ssid, signal, secure, inUse, saved }]
    readonly property bool hasWifi: links.some(l => l.type === "wifi")
    readonly property var adapter: Bluetooth.defaultAdapter
    property string note: ""
    onActiveChanged: {
        if (active) { refresh(); forceActiveFocus() }
        else if (adapter && adapter.discovering) adapter.discovering = false
    }
    function refresh() { if (!linkP.running) linkP.running = true; if (hasWifi && !wifiP.running) wifiP.running = true }

    Process {
        id: linkP
        command: ["sh", "-c", "for d in $(nmcli -t -f DEVICE,TYPE dev | grep -E ':(ethernet|wifi)$' | cut -d: -f1); do " +
            "echo \"$d|$(nmcli -t -g GENERAL.TYPE,GENERAL.STATE,GENERAL.CONNECTION,IP4.ADDRESS dev show $d | tr '\\n' '|')$(cat /sys/class/net/$d/speed 2>/dev/null)\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const l of text.split("\n")) {
                    const p = l.split("|"); if (p.length < 5) continue
                    out.push({ dev: p[0], type: p[1], state: (p[2] ?? "").replace(/^\d+ \(|\)$/g, ""), conn: p[3] === "--" ? "" : p[3], ip: p[4], speed: p[5] ?? "" })
                }
                root.links = out
                if (root.hasWifi && !wifiP.running) wifiP.running = true
            }
        }
    }
    Process {
        id: wifiP
        command: ["sh", "-c", "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null; echo @@; nmcli -t -f NAME,TYPE con show 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [a, b] = text.split("@@")
                const saved = (b ?? "").split("\n").map(l => Net.splitNm(l)).filter(p => p[1] === "802-11-wireless" && p[0]).map(p => p[0])
                const seen = {}, out = []
                for (const l of a.split("\n")) {
                    const f = Net.splitNm(l); if (f.length < 4 || !f[1] || seen[f[1]]) continue
                    seen[f[1]] = true
                    out.push({ ssid: f[1], signal: parseInt(f[2]) || 0, secure: f[3] !== "" && f[3] !== "--", inUse: f[0] === "*", saved: saved.includes(f[1]) })
                }
                root.wifi = out.sort((x, y) => (y.inUse - x.inUse) || (y.signal - x.signal))
            }
        }
    }
    Process { id: actP; onExited: { root.note = ""; root.refresh() } }
    Timer { interval: 5000; repeat: true; running: root.active; onTriggered: root.refresh() }

    component Card: Rectangle { radius: Theme.px(12); color: Theme.pitchCard }
    component Head: Text { color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(2) } }
    component Pill: MouseArea {
        id: pl
        property string text: ""
        property bool on: false
        implicitWidth: pt.implicitWidth + Theme.px(22); implicitHeight: Theme.px(24)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Rectangle { anchors.fill: parent; radius: height / 2; color: pl.on ? Theme.primary : Qt.rgba(1, 1, 1, pl.containsMouse ? 0.16 : 0.08); Behavior on color { ColorAnimation { duration: 140 } } }
        Text { id: pt; anchors.centerIn: parent; text: pl.text; color: pl.on ? "#14141f" : Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } }
    }

    Flickable {
        anchors { fill: parent; margins: Theme.px(20) }
        contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width; spacing: Theme.px(10)

            Head { text: "CONNECTION" }
            Repeater {
                model: root.links
                delegate: Card {
                    id: lc
                    required property var modelData
                    width: col.width; height: Theme.px(58)
                    readonly property bool up: modelData.state.startsWith("connected")
                    Rectangle { x: Theme.px(14); anchors.verticalCenter: parent.verticalCenter; width: Theme.px(9); height: width; radius: width / 2; color: lc.up ? "#7fd18b" : Theme.pillDim }
                    Column { x: Theme.px(34); anchors.verticalCenter: parent.verticalCenter; spacing: Theme.px(3)
                        Text { text: (lc.modelData.type === "wifi" ? "Wi-Fi" : "Wired") + "  ·  " + (lc.modelData.conn || lc.modelData.dev); color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold } }
                        Text { text: lc.up ? (lc.modelData.ip.split("/")[0] || "no address") + (lc.modelData.speed ? "  ·  " + lc.modelData.speed + " Mb/s" : "") : lc.modelData.state; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } } }
                    Pill { anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                        text: lc.up ? "Disconnect" : "Connect"
                        onClicked: { if (actP.running) return; root.note = "working…"; actP.command = ["nmcli", "dev", lc.up ? "disconnect" : "connect", lc.modelData.dev]; actP.running = true } }
                }
            }
            Text { visible: root.links.length === 0; text: "no network adapters found"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true } }

            // ---- Wi-Fi (only with an adapter) ----
            Item { visible: root.hasWifi; width: 1; height: Theme.px(2) }
            Row { visible: root.hasWifi; spacing: Theme.px(10)
                Head { text: "WI-FI"; anchors.verticalCenter: parent.verticalCenter }
                Pill { text: Net.wifiOn ? "On" : "Off"; on: Net.wifiOn; onClicked: Net.toggleWifi() } }
            Repeater {
                model: root.hasWifi ? root.wifi.slice(0, 6) : []
                delegate: Card {
                    id: wc
                    required property var modelData
                    width: col.width; height: Theme.px(36)
                    Text { x: Theme.px(14); anchors.verticalCenter: parent.verticalCenter; text: wc.modelData.ssid + (wc.modelData.secure ? "  🔒" : ""); color: wc.modelData.inUse ? Theme.primary : Theme.pillText; elide: Text.ElideRight; width: parent.width - Theme.px(160)
                        font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: wc.modelData.inUse ? Font.Bold : Font.Normal } }
                    Text { anchors { right: wcB.left; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter } text: wc.modelData.signal + "%"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    Pill { id: wcB; anchors { right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                        visible: wc.modelData.inUse || wc.modelData.saved || !wc.modelData.secure
                        text: wc.modelData.inUse ? "Leave" : "Join"
                        onClicked: { if (actP.running) return; root.note = "working…"; actP.command = wc.modelData.inUse ? ["nmcli", "con", "down", wc.modelData.ssid] : ["nmcli", "dev", "wifi", "connect", wc.modelData.ssid]; actP.running = true } }
                }
            }

            // ---- Bluetooth ----
            Item { width: 1; height: Theme.px(2) }
            Row { spacing: Theme.px(10)
                Head { text: "BLUETOOTH"; anchors.verticalCenter: parent.verticalCenter }
                Pill { text: Net.btOn ? "On" : "Off"; on: Net.btOn; onClicked: Net.toggleBt() }
                Pill {
                    visible: Net.btOn && root.adapter !== null
                    text: (root.adapter && root.adapter.discovering) ? "Scanning…" : "Scan"
                    on: root.adapter ? root.adapter.discovering : false
                    onClicked: if (root.adapter) root.adapter.discovering = !root.adapter.discovering
                }
            }
            Repeater {
                model: (root.adapter && root.adapter.enabled) ? Bluetooth.devices : null
                delegate: Card {
                    id: bc
                    required property var modelData
                    readonly property string dispName: bc.modelData.name || bc.modelData.deviceName || ""
                    visible: modelData.paired || modelData.connected || dispName !== ""
                    width: col.width; height: visible ? Theme.px(44) : 0
                    Text { anchors { left: parent.left; leftMargin: Theme.px(14); right: btBtns.left; rightMargin: Theme.px(10) } y: Theme.px(7); text: bc.dispName || bc.modelData.address; color: bc.modelData.connected ? Theme.primary : Theme.pillText; elide: Text.ElideRight
                        font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: bc.modelData.connected ? Font.Bold : Font.Normal } }
                    Text { x: Theme.px(14); y: Theme.px(25); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                        text: (bc.modelData.connected ? "connected" : bc.modelData.pairing ? "pairing…" : bc.modelData.paired ? "paired" : "discoverable") + (bc.modelData.batteryAvailable ? "  ·  " + Math.round(bc.modelData.battery * 100) + "%" : "") }
                    Row {
                        id: btBtns
                        anchors { right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(6)
                        Pill {
                            visible: bc.modelData.paired && !bc.modelData.connected && !bc.modelData.pairing
                            opacity: containsMouse ? 0.95 : 0.65
                            text: "Forget"
                            onClicked: {
                                if (bc.modelData.forget) bc.modelData.forget()
                                else Quickshell.execDetached(["bluetoothctl", "remove", bc.modelData.address])
                            }
                        }
                        Pill {
                            text: bc.modelData.connected ? "Disconnect" : bc.modelData.paired ? "Connect" : bc.modelData.pairing ? "Pairing…" : "Pair"
                            onClicked: {
                                if (bc.modelData.connected) bc.modelData.disconnect()
                                else if (bc.modelData.paired) bc.modelData.connect()
                                else if (!bc.modelData.pairing) bc.modelData.pair()
                            }
                        }
                    }
                }
            }
            Text { visible: !Net.btOn; text: "bluetooth is off"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true } }
            Text { text: root.note; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }
    }
}
