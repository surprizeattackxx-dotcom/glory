pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Clipboard history service. Watches the Wayland clipboard via wl-paste --watch
// and maintains an in-memory + on-disk ring (max 50, text only, deduplicated).
// Persists to ~/.cache/glory/clipboard.json across reloads.
Singleton {
    id: root

    // History newest-first. Each entry: { value, preview }
    property var history: []
    // Don't re-add text that glory itself just copied
    property string lastSelf: ""

    readonly property bool enabled: Config.s.clipHist
    // switching it off forgets everything (it is plain text, not a log)
    onEnabledChanged: if (!enabled) clear()

    // ── persist ──────────────────────────────────────────────────────────────
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.cache/glory/clipboard.json"
        printErrors: false
        onLoaded: {
            try {
                // merge: keep whatever the watcher captured while the file was loading
                const saved = JSON.parse(text())
                if (!Array.isArray(saved)) return
                const seen = new Set(root.history.map(h => h.value))
                root.history = root.history.concat(saved.filter(h => h && !seen.has(h.value))).slice(0, 50)
            } catch (e) {}
        }
    }
    function save() { file.setText(JSON.stringify(history)) }

    // ── watcher ──────────────────────────────────────────────────────────────
    // scripts/clipboard-watch.py wraps `wl-paste --watch` and emits one JSON
    // line per change, so multi-line clipboard entries stay in one piece.
    Process {
        id: watcher
        running: root.enabled
        command: ["python3", Quickshell.shellPath("scripts/clipboard-watch.py")]
        stdout: SplitParser {
            onRead: data => {
                try { root._ingest(JSON.parse(data).value) } catch (e) {}
            }
        }
    }

    // ── public API ───────────────────────────────────────────────────────────
    function copy(value) {
        lastSelf = value
        Quickshell.execDetached(["wl-copy", "--", value])
    }

    function clear() { history = []; save() }

    function remove(value) {
        history = history.filter(h => h.value !== value)
        save()
    }

    // ── internal ─────────────────────────────────────────────────────────────
    function _ingest(raw) {
        const text = String(raw ?? "").replace(/\s+$/, "")
        if (!text.trim()) return
        // Ignore our own copies to avoid circular entries
        if (text === lastSelf) { lastSelf = ""; return }
        // Deduplicate: remove any existing entry with same value, push to front
        const now = history.filter(h => h.value !== text)
        // One-line preview: the drawer rows must not grow with multi-line entries
        const first = text.split("\n").find(l => l.trim() !== "") ?? text
        const preview = first.length > 110 ? first.slice(0, 107) + "…" : first
        now.unshift({ value: text, preview: preview })
        history = now.slice(0, 50)
        save()
    }

    IpcHandler {
        target: "clipboard"
        function clear(): void { root.clear() }
        function list(): string { return root.history.map(h => h.preview).join("\n") }
        function copy(v: string): void { root.copy(v) }
    }
}
