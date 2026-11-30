pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Agent permission requests shown in the pill (idea: Panacea agent-approval, MIT).
// scripts/glory-approve.py (a Claude Code PermissionRequest hook) calls
//   qs -c glory ipc call approve ask <id> <agent> <tool> <text> <where>
// and waits for $XDG_RUNTIME_DIR/glory-approve/<id> to contain "allow" or "deny".
// No answer in time = the hook gives up and the agent shows its normal prompt.
Singleton {
    id: root

    readonly property int timeoutMs: Math.max(5, Config.s.approvalSeconds) * 1000
    property var queue: []                       // {id, agent, tool, text, where, deadline}
    readonly property var current: queue.length ? queue[0] : null
    property real now: Date.now()
    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/glory-approve"

    Timer {
        interval: 200; repeat: true
        running: root.queue.length > 0
        onTriggered: {
            root.now = Date.now()
            const live = root.queue.filter(q => q.deadline > root.now)
            if (live.length !== root.queue.length) root.queue = live
        }
    }

    function ask(id, agent, tool, text, where) {
        if (!/^[A-Za-z0-9_-]{4,64}$/.test(id)) return
        now = Date.now()
        queue = queue.concat([{ id: id, agent: agent, tool: tool, text: text, where: where, deadline: now + timeoutMs }])
        if (!Desk.dnd) Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/message.oga"])
    }
    function answer(id, decision) {
        if (!/^[A-Za-z0-9_-]{4,64}$/.test(id) || (decision !== "allow" && decision !== "deny")) return
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf %s "$3" > "$1/$2.tmp" && mv "$1/$2.tmp" "$1/$2"',
                                 "sh", dir, id, decision])
        queue = queue.filter(q => q.id !== id)
    }
    function drop(id) { queue = queue.filter(q => q.id !== id) }
    function left(q) { return q ? Math.max(0, q.deadline - now) : 0 }

    IpcHandler {
        target: "approve"
        function ask(id: string, agent: string, tool: string, text: string, where: string): void { root.ask(id, agent, tool, text, where) }
        function cancel(id: string): void { root.drop(id) }
        function answer(id: string, decision: string): void { root.answer(id, decision) }
        function allow(): void { if (root.current) root.answer(root.current.id, "allow") }
        function deny(): void { if (root.current) root.answer(root.current.id, "deny") }
        function pending(): int { return root.queue.length }
    }
}
