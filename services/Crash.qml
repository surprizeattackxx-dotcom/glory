pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Crash island (idea: Omarchy's crash diagnosis, with the privacy fixed). Watches the journal for systemd-coredump entries and raises a notice:
// "<app> crashed (SIGSEGV)  ·  click to diagnose". Nothing leaves the machine until you click. Then scripts/crash-brief.py gathers the
// facts (the stack trace coredumpctl already symbolized, OOM check, neighbours; never the core file; secrets scrubbed from the command line) and
// they go to the Ask chat, where you can read exactly what was sent.
//   Spotlight:  / crash   (list)   |   / crash mute <app>
Singleton {
    id: root
    readonly property string msgId: "fc2e22bc6ee647b6b90729ab34a250b1"       // systemd's "process dumped core" message id
    property var items: []                       // newest first: { pid, exe, name, sig, ts (usec), cmd }
    property var muted: []
    property string diagnosing: ""

    function parse(line) {
        try {
            const d = JSON.parse(line)
            const exe = d.COREDUMP_EXE || ""
            return { pid: String(d.COREDUMP_PID || ""), exe: exe, name: exe.split("/").pop() || d.COREDUMP_COMM || "?", sig: d.COREDUMP_SIGNAL_NAME || ("signal " + d.COREDUMP_SIGNAL),
                     ts: String(d.COREDUMP_TIMESTAMP || ""), cmd: String(d.COREDUMP_CMDLINE || "").slice(0, 160) }
        } catch (e) { return null }
    }
    function ago(ts) {
        const m = Math.round((Date.now() - Number(ts) / 1000) / 60000)
        return m < 1 ? "just now" : m < 90 ? m + " min ago" : m < 2880 ? Math.round(m / 60) + " h ago" : Math.round(m / 1440) + " days ago"
    }

    // history, once at startup
    Process {
        running: true
        command: ["journalctl", "--no-pager", "-q", "-n", "15", "-o", "json", "MESSAGE_ID=" + root.msgId]
        stdout: StdioCollector {
            onStreamFinished: root.items = text.trim().split("\n").map(l => root.parse(l)).filter(x => x && x.pid).reverse()
        }
    }
    // live
    Process {
        running: Config.s.crashWatch
        command: ["journalctl", "-f", "--no-pager", "-q", "-n", "0", "-o", "json", "MESSAGE_ID=" + root.msgId]
        stdout: SplitParser {
            onRead: line => {
                const c = root.parse(line); if (!c || !c.pid) return
                root.items = [c].concat(root.items).slice(0, 15)
                if (root.muted.indexOf(c.name) >= 0 || Desk.gameMode) return
                Island.splash("\uf06a", c.name + " crashed", c.sig + "  ·  click to diagnose", "warn", -1, 9000, () => root.diagnose(c.pid))
            }
        }
    }

    function mute(name) { if (muted.indexOf(name) < 0) { muted = muted.concat([name]); muteFile.setText(JSON.stringify(muted)); Island.splash("\uf1f6", name, "crash alerts muted", "dim", -1, 1800) } }
    function unmute(name) { muted = muted.filter(x => x !== name); muteFile.setText(JSON.stringify(muted)) }
    FileView {
        id: muteFile
        path: Quickshell.env("HOME") + "/.local/state/glory-crash-mute.json"
        printErrors: false
        onLoaded: { try { root.muted = JSON.parse(text()) } catch (e) {} }
    }

    function diagnose(pid) {
        const c = items.find(x => x.pid === String(pid))
        if (!c || brief.running) return false
        diagnosing = c.name + " (" + c.sig + ")"
        brief.command = [Quickshell.shellPath("scripts/crash-brief.py"), c.pid, c.ts]
        brief.running = true
        Island.splash("\uf002", "Reading the crash", c.name, "dim", -1, 2200)
        return true
    }
    Process {
        id: brief
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) { Island.splash("\uf071", "Couldn't read that crash", "", "dim", -1, 3000); return }
                Ask.reset()
                Ask.ask("Diagnose this crash on my machine from the facts below. Work only from the evidence: say what the trace shows, rule out boring causes " +
                        "(out of memory, my own testing around that time), never invent function names for unresolved frames, and say plainly whether it looks worth " +
                        "reporting upstream. Keep it short.\n\n" + text.slice(0, 9000))
                Desk.pillScreen = Quickshell.screens.find(s => s.name === Desk.pillScreen)?.name ?? Desk.pillScreen
                Desk.pillState = "ask"
            }
        }
    }

    IpcHandler {
        target: "crash"
        function list(): string { return JSON.stringify(root.items.map(c => ({ pid: c.pid, name: c.name, sig: c.sig, ago: root.ago(c.ts) }))) }
        function diagnose(pid: string): bool { return root.diagnose(pid) }
        function mute(name: string): void { root.mute(name) }
        function unmute(name: string): void { root.unmute(name) }
        function muted(): string { return JSON.stringify(root.muted) }
    }
}
