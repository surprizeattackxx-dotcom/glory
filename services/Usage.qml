pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Claude Code usage on this machine: tokens and requests today and over 7 days, from the local transcripts (scripts/glory-usage.py).
// It is what you have SPENT, not what is LEFT: Claude doesn't expose the remaining quota to local tools. Antigravity (agy) isn't counted
// (no local usage record found). Spotlight:  / usage
Singleton {
    id: root
    property var data: ({ today: {}, week: {}, perDay: {} })
    property bool loaded: false
    function refresh() { if (!proc.running) proc.running = true }
    Process {
        id: proc
        command: [Quickshell.shellPath("scripts/glory-usage.py")]
        stdout: StdioCollector { onStreamFinished: { try { root.data = JSON.parse(text); root.loaded = true } catch (e) {} } }
    }
    Timer { interval: 600000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.refresh() }

    function fmt(n) { n = n || 0; return n >= 1e6 ? (n / 1e6).toFixed(1) + "M" : n >= 1e3 ? (n / 1e3).toFixed(1) + "k" : String(n) }
    // fresh tokens = what you typed in + what the model wrote; cache reads are shown apart because they are cheap and huge
    function line(p) { return fmt((p.input || 0) + (p.output || 0)) + " tokens  ·  " + (p.requests || 0) + " requests  ·  " + fmt(p.cache_read) + " read from cache" }
    function models(p) { const m = p.models || {}; return Object.keys(m).map(k => k.replace(/^claude-/, "") + " " + fmt(m[k])).join("  ·  ") }

    IpcHandler {
        target: "usage"
        function state(): string { return JSON.stringify(root.data) }
        function refresh(): void { root.refresh() }
    }
}
