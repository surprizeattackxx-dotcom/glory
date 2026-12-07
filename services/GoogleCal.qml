pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Google Calendar sign-in (scripts/gcal.py). You make your own Google Cloud OAuth client once (docs/google-calendar-setup.md), paste its id and
// secret into Settings, press Connect, approve in the browser; after that every calendar ticked in Google Calendar shows in GLORY, read-only.
// The id/secret and the token live in ~/.config/glory (mode 600). They are never put in Config, argv or logs.
Singleton {
    id: root
    readonly property string script: Quickshell.shellPath("scripts/gcal.py")
    readonly property string py: Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python"
    property bool clientSet: false
    property bool secretSet: false
    property bool connected: false
    property string email: ""
    property bool busy: false
    property string message: ""

    function refreshStatus() { if (!statusP.running) statusP.running = true }
    Component.onCompleted: refreshStatus()
    Process {
        id: statusP
        command: [root.py, root.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const j = JSON.parse(text); root.clientSet = j.client; root.secretSet = j.secret; root.connected = j.connected; root.email = j.email || "" } catch (e) {}
            }
        }
    }

    // id/secret go in on stdin, so they never appear in the process list
    property string pendingJson: ""
    function setClient(id, secret) {
        if (!id.trim() && !secret.trim()) return
        if (!id.trim() && !clientSet) { message = "Enter the client ID first"; return }
        if (authP.running) { restartAuth = false; authP.signal(15) }          // a pending sign-in belongs to the old client
        pendingJson = JSON.stringify({ client_id: id.trim(), client_secret: secret.trim() })
        setP.stdinEnabled = true          // onStarted closes it after writing; without this every save after the first sends nothing
        setP.running = true
    }
    Process {
        id: setP
        command: [root.py, root.script, "setclient"]
        stdinEnabled: true
        onStarted: { write(root.pendingJson); root.pendingJson = ""; stdinEnabled = false }
        stdout: StdioCollector { onStreamFinished: { root.message = text.trim() === "ok" ? "Saved" : "Couldn't save"; root.refreshStatus() } }
    }

    // Connect always works: a stale attempt (a browser tab that errored or was closed leaves the script waiting) is stopped and a fresh one starts
    property bool restartAuth: false
    function connect() {
        if (authP.running) { restartAuth = true; authP.signal(15); return }
        busy = true; message = "Opening Google in your browser…"
        authP.running = true
    }
    function cancel() { restartAuth = false; if (authP.running) authP.signal(15); busy = false; message = "Cancelled" }
    function disconnect() { outP.running = true }
    Process {
        id: authP
        command: [root.py, root.script, "auth"]
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("OK")) {
                    root.busy = false; root.message = "Connected"; root.refreshStatus()
                    Island.splash("\uf133", "Google Calendar connected", line.slice(3).trim(), "ok", -1, 3000)
                    Cal.refresh()
                } else if (line.startsWith("URL")) root.message = "Waiting for you to approve in the browser…"
            }
        }
        stderr: StdioCollector { onStreamFinished: { if (text.trim()) { root.busy = false; root.message = text.trim().replace(/^ERR /, "") } } }
        onExited: { root.busy = false; if (root.restartAuth) { root.restartAuth = false; root.connect() } }
    }
    Process { id: outP; command: [root.py, root.script, "logout"]; onExited: { root.message = "Disconnected"; root.refreshStatus(); Cal.refresh() } }

    function openConsole() { Quickshell.execDetached(["xdg-open", "https://console.cloud.google.com/apis/credentials"]) }

    IpcHandler {
        target: "gcal"
        function state(): string { return JSON.stringify({ client: root.clientSet, secret: root.secretSet, connected: root.connected, email: root.email, busy: root.busy, message: root.message }) }
        function connect(): void { root.connect() }
        function cancel(): void { root.cancel() }
        function disconnect(): void { root.disconnect() }
        function refresh(): void { root.refreshStatus(); Cal.refresh() }
    }
}
