pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Ask Claude from the pill (idea: end-4's AI sidebar). Spotlight "@ question" starts a chat;
// the answer streams in from `claude -p --output-format stream-json --include-partial-messages`.
// Follow-ups resume the same Claude session. Web search/fetch only, pre-approved; no shell/file tools.
Singleton {
    id: root
    property var turns: []              // [{ q, a, done, error }]
    property string session: ""
    readonly property bool busy: proc.running
    readonly property var last: turns.length ? turns[turns.length - 1] : null
    signal changed()

    readonly property string sys: "You are GLORY, the assistant built into Donnie's desktop shell (Hyprland on SteamOS, Detroit). "
        + "Answer in plain text, no markdown, no bullet symbols, no headings. Be brief: 1-5 short sentences unless asked for more. "
        + "Use web search only when the question needs current info. Today is " + Qt.formatDate(new Date(), "dddd, MMMM d yyyy") + "."

    function ask(q) {
        q = (q || "").trim()
        if (!q) return
        if (proc.running) proc.signal(15)
        const t = turns.slice(); t.push({ q: q, a: "", done: false, error: "" }); turns = t
        buf = ""
        const args = ["claude", "-p", "--output-format", "stream-json", "--verbose", "--include-partial-messages",
                      "--strict-mcp-config", "--model", Config.s.askModel || "sonnet",
                      "--tools", "WebSearch,WebFetch", "--allowedTools", "WebSearch", "WebFetch",
                      "--append-system-prompt", sys]
        if (session) args.push("--resume", session)
        args.push("--", q)
        proc.command = args
        proc.running = true
    }
    function reset() { if (proc.running) proc.signal(15); turns = []; session = "" }
    function stop() { if (proc.running) proc.signal(15) }

    function patchLast(fn) {
        if (!turns.length) return
        const t = turns.slice(); const l = Object.assign({}, t[t.length - 1]); fn(l); t[t.length - 1] = l; turns = t
    }

    property string buf: ""
    Process {
        id: proc
        workingDirectory: Quickshell.env("HOME")
        environment: ({ "GLORY_ASK": "1" })     // the approval hook ignores these runs
        stdout: SplitParser {
            onRead: line => {
                let d
                try { d = JSON.parse(line) } catch (e) { return }
                if (d.session_id && !root.session) root.session = d.session_id
                if (d.type === "stream_event" && d.event?.type === "content_block_delta" && d.event.delta?.type === "text_delta")
                    root.patchLast(l => l.a += d.event.delta.text)
                else if (d.type === "stream_event" && d.event?.type === "content_block_start" && d.event.content_block?.type === "server_tool_use")
                    root.patchLast(l => l.searching = true)
                else if (d.type === "stream_event" && d.event?.type === "content_block_start" && d.event.content_block?.type === "text")
                    root.patchLast(l => { if (l.a && !l.a.endsWith("\n")) l.a += "\n\n"; l.searching = false })
                else if (d.type === "result") {
                    if (d.session_id) root.session = d.session_id
                    root.patchLast(l => { l.done = true; l.searching = false
                        if (d.is_error) l.error = String(d.result || d.subtype || "error")
                        else if (!l.a.trim() && d.result) l.a = d.result })
                }
            }
        }
        stderr: StdioCollector { id: err }
        onExited: code => root.patchLast(l => { if (!l.done) { l.done = true; l.searching = false
            if (code !== 0 && code !== 143 && !l.a) l.error = err.text.trim().split("\n").pop() || ("claude exited " + code) } })
    }

    IpcHandler {
        target: "ask"
        function ask(q: string): void { root.ask(q); Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen; Desk.pillState = "ask" }
        function open(): void { Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen; Desk.pillState = "ask" }
        function reset(): void { root.reset() }
        function last(): string { return root.last ? JSON.stringify(root.last) : "" }
    }
}
