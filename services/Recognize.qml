pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// "What song is this?" — scripts/recognize.py listens to the speakers for ~7 s
// and asks Shazam. Island shows a listening state, then the result card.
Singleton {
    id: root
    property string state: "idle"            // idle | listening | found | failed
    property var result: ({ title: "", artist: "", art: "", url: "", error: "" })
    property bool hold: false
    readonly property bool busy: state === "listening"
    readonly property bool showing: state !== "idle"

    function start() {
        if (busy) return
        state = "listening"
        result = { title: "", artist: "", art: "", url: "", error: "" }
        proc.running = true
    }
    function dismiss() { state = "idle"; hold = false; hideT.stop() }

    Process {
        id: proc
        command: [Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python", Quickshell.shellPath("scripts/recognize.py"), "7"]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null
                for (const ln of text.split("\n")) { try { const o = JSON.parse(ln); if (o && "ok" in o) j = o } catch (e) {} }
                if (j && j.ok) { root.result = { title: j.title, artist: j.artist, art: j.art, url: j.url, error: "" }; root.state = "found" }
                else {
                    const fallback = text.trim() === "" ? "recognition helper unavailable (check ~/.local/share/glory/venv)" : "something went wrong"
                    root.result = { title: "", artist: "", art: "", url: "", error: j?.error ?? fallback }
                    root.state = "failed"
                }
                hideT.interval = root.state === "found" ? 12000 : 4000
                hideT.restart()
            }
        }
    }
    Timer { id: hideT; onTriggered: if (root.hold) restart(); else root.state = "idle" }

    IpcHandler {
        target: "recognize"
        function start(): void { root.start() }
        function dismiss(): void { root.dismiss() }
        function status(): string { return root.state + " " + root.result.title + " — " + root.result.artist + root.result.error }
    }
}
