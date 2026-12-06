pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Coding agents at a glance (Claude Code, and anything else that can call the IPC). scripts/glory-agentstat.py is a Claude Code hook
// that reports: working (prompt sent), waiting (needs you), done (finished its turn), gone (session ended).
//   qs -c glory ipc call agents set <id> <agent> <state> <text>
Singleton {
    id: root
    property var items: []                       // [{ id, agent, state, text, at }]
    property real now: Date.now()
    readonly property int waiting: items.filter(i => i.state === "waiting").length + Approvals.queue.length
    readonly property int working: items.filter(i => i.state === "working").length
    readonly property int finished: items.filter(i => i.state === "done").length
    readonly property bool active: Config.s.agentIsland && (items.length > 0 || Approvals.queue.length > 0)
    // what the chip shows: needs-you beats working beats done
    readonly property string top: waiting > 0 ? "waiting" : working > 0 ? "working" : "done"
    readonly property var topItem: items.find(i => i.state === top) ?? null

    function set(id, agent, state, text) {
        if (!/^[A-Za-z0-9_.-]{1,64}$/.test(id)) return
        now = Date.now()
        const prev = items.find(i => i.id === id)
        let list = items.filter(i => i.id !== id)
        if (state !== "gone") list = list.concat([{ id: id, agent: agent || "agent", state: state, text: String(text || "").slice(0, 80), at: now }])
        items = list
        if (state === "done" && prev && prev.state === "working" && Config.s.agentIsland && !Desk.gameMode)
            Island.splash("\uf00c", (agent || "Agent") + " finished", String(text || "").slice(0, 60), "ok", -1, 3500)
    }
    // finished ones fade after 2 minutes, a "working" with no news for 20 min is assumed dead
    Timer {
        interval: 5000; repeat: true; running: root.items.length > 0
        onTriggered: {
            root.now = Date.now()
            const keep = root.items.filter(i => root.now - i.at < (i.state === "done" ? 120000 : 1200000))
            if (keep.length !== root.items.length) root.items = keep
        }
    }
    IpcHandler {
        target: "agents"
        function set(id: string, agent: string, state: string, text: string): void { root.set(id, agent, state, text) }
        function clear(): void { root.items = [] }
        function state(): string { return JSON.stringify({ waiting: root.waiting, working: root.working, done: root.finished, items: root.items }) }
    }
}
