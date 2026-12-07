pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Screenshot island. Noctalia's screenshots land in the clipboard only (no file, no toast), so this
// watches the clipboard for images, keeps a cached copy and offers Save / Annotate / Open on the pill.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("HOME") + "/.cache/glory/shots"
    readonly property string saveDir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    property var current: null            // { path, t }
    property bool hold: false
    property bool ready: false
    Timer { running: true; interval: 2500; onTriggered: root.ready = true }      // the clipboard's old image isn't news

    function show(path) { current = { path: path, t: Date.now() }; life.restart() }
    function dismiss() { life.stop(); current = null; hold = false }
    Timer { id: life; interval: 8000; onTriggered: if (root.hold) restart(); else root.current = null }

    function save() {
        if (!current) return
        const f = saveDir + "/Screenshot-" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") + ".png"
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && cp "$2" "$3"', "sh", saveDir, current.path, f])
        dismiss()
        Island.splash("\uf0c7", "Saved", f.replace(Quickshell.env("HOME"), "~"), "ok", -1, 2800)
    }
    function annotate() {
        if (!current) return
        const p = current.path
        dismiss()
        Desk.annotatePath = p
    }
    function annotateRegion() {
        if (regAnnotP.running) return
        regAnnotP.running = true
    }
    Process {
        id: regAnnotP
        command: ["sh", "-c",
            'geom=$(slurp -d -b 00000055 -c 89d0f5ff -w 2 </dev/null) || exit 1; ' +
            'f="' + root.dir + '/annot-$(date +%s%N).png"; mkdir -p "' + root.dir + '"; ' +
            'grim -g "$geom" "$f" && echo "$f"'
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim()
                if (f.startsWith("/")) Desk.annotatePath = f
            }
        }
    }
    // ---- Circle-to-Search / Screen Translate (uses scripts/ocr.sh) ----
    function lens(path, mode) {
        if (lensP.running) return
        lensP.mode = mode || "search"
        lensP.command = ["sh", "-c", 'out=$(sh "$1" $2); rc=$?; printf "%s\\n" "$rc"; printf "%s" "$out"', "sh", Quickshell.shellPath("scripts/ocr.sh"), path ?? ""]
        lensP.running = true
    }
    function lensCurrent() { if (current) { const p = current.path; dismiss(); lens(p, "search") } }
    function translateCurrent() { if (current) { const p = current.path; dismiss(); lens(p, "translate") } }
    Process {
        id: lensP
        property string mode: "search"
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n"), rc = text.slice(0, nl).trim(), body = text.slice(nl + 1).trim()
                if (rc === "1") return
                if (rc !== "0" || !body) { Island.splash("\uf002", "No text found", "try a tighter box around it", "dim", -1, 2800); return }
                if (lensP.mode === "translate") {
                    Ask.ask("Translate this text to English cleanly and naturally:\n\n" + body)
                    Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
                    Desk.pillState = "ask"
                } else {
                    Quickshell.execDetached(["xdg-open", Config.engine().url + encodeURIComponent(body.slice(0, 300))])
                    Island.splash("\uf002", "Searching web", body.split("\n")[0].slice(0, 48), "ok", -1, 2400)
                }
            }
        }
    }
    // ---- text from the screen: drag a region, or read the screenshot on the pill; the text goes to the clipboard ----
    function ocr(path) {
        if (ocrP.running) return
        ocrP.command = ["sh", "-c", 'out=$(sh "$1" $2); rc=$?; printf "%s\\n" "$rc"; printf "%s" "$out"', "sh", Quickshell.shellPath("scripts/ocr.sh"), path ?? ""]
        ocrP.running = true
    }
    function ocrCurrent() { if (current) { const p = current.path; dismiss(); ocr(p) } }
    Process {
        id: ocrP
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n"), rc = text.slice(0, nl).trim(), body = text.slice(nl + 1).trim()
                if (rc === "1") return                                   // cancelled
                if (rc !== "0" || !body) { Island.splash("\uf15c", "No text found", "try a tighter box around it", "dim", -1, 2800); return }
                const first = body.split("\n")[0], lines = body.split("\n").length
                Island.splash("\uf15c", "Text copied", (first.length > 54 ? first.slice(0, 54) + "…" : first) + (lines > 1 ? "  ·  " + lines + " lines" : ""), "ok", -1, 3600)
            }
        }
    }
    // ---- colour picker: click a pixel, the hex goes to the clipboard ----
    function pickColor() {
        if (colP.running) return
        colP.running = true
    }
    Process {
        id: colP
        command: ["sh", Quickshell.shellPath("scripts/pick-color.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                const h = text.trim()
                if (/^#[0-9a-f]{6}$/i.test(h)) Island.splash("\uf1fb", h.toUpperCase(), "copied  ·  rgb(" + parseInt(h.slice(1, 3), 16) + ", " + parseInt(h.slice(3, 5), 16) + ", " + parseInt(h.slice(5, 7), 16) + ")", "ok", -1, 3200)
            }
        }
    }
    function open() { if (current) Quickshell.execDetached(["xdg-open", current.path]); dismiss() }

    Process {
        running: Config.s.shotIsland
        command: ["wl-paste", "--type", "image/png", "--watch", "sh", "-c",
                  'f="' + root.dir + '/$(date +%s%N).png"; mkdir -p "' + root.dir + '"; cat > "$f"; if [ -s "$f" ]; then echo "$f"; else rm -f "$f"; fi']
        stdout: SplitParser {
            onRead: line => {
                const f = line.trim()
                if (!f.startsWith("/")) return
                if (!root.ready || !Config.s.shotIsland || Desk.gameMode) { Quickshell.execDetached(["rm", "-f", f]); return }
                root.show(f)
            }
        }
    }
    // keep the cache small: nothing older than a day
    Timer { running: true; interval: 3600000; triggeredOnStart: true
        onTriggered: Quickshell.execDetached(["find", root.dir, "-name", "*.png", "-mmin", "+1440", "-delete"]) }

    IpcHandler {
        target: "shots"
        function test(path: string): void { root.show(path) }
        function save(): void { root.save() }
        function ocr(path: string): void { root.ocr(path) }
        function annotate(): void { root.annotateRegion() }
        function lens(path: string): void { root.lens(path, "search") }
        function translate(path: string): void { root.lens(path, "translate") }
        function color(): void { root.pickColor() }
        function state(): string { return JSON.stringify({ cur: root.current?.path ?? "" }) }
    }
}
