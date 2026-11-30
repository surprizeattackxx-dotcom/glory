import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services

// Spotlight state of the pill: title + count, search field, app list.
// Prefixes: = math/units (qalc) · ? web · > terminal · : emoji · ! packages · # keybinds;
// durations (25m, 1h30, 1:30) start a timer, "sw" a stopwatch. (ChillPill-style layout.)
Item {
    id: root
    property bool active: false
    signal done()
    implicitHeight: col.implicitHeight + Theme.px(32)

    onActiveChanged: if (active) { input.text = Desk.spotlightSeed; Desk.spotlightSeed = ""; input.cursorPosition = input.text.length; input.forceActiveFocus() } else input.focus = false

    property string query: ""

    // ---- async providers ---------------------------------------------------
    // =expr that the JS calculator can't do (units, currency, functions) -> qalc
    property string qalcFor: ""
    property string qalcOut: ""
    Timer { id: qalcDebounce; interval: 160; onTriggered: { qalc.running = false; qalc.expr = root.qalcWant; qalc.running = true } }
    readonly property string qalcWant: query.trim().startsWith("=") ? query.trim().slice(1).trim() : ""
    onQalcWantChanged: if (qalcWant) qalcDebounce.restart()
    Process {
        id: qalc
        property string expr: ""
        command: ["qalc", "-t", "-s", "update exchange rates 1", expr]
        stdout: StdioCollector { onStreamFinished: { root.qalcFor = qalc.expr; root.qalcOut = text.trim().split("\n").pop() } }
    }

    // !pkg -> pacman -Ss
    property var pkgs: []
    property string pkgFor: ""
    readonly property string pkgWant: query.trim().startsWith("!") ? query.trim().slice(1).trim() : ""
    onPkgWantChanged: if (pkgWant.length >= 2) pkgDebounce.restart()
    Timer { id: pkgDebounce; interval: 300; onTriggered: { pac.running = false; pac.term = root.pkgWant; pac.running = true } }
    Process {
        id: pac
        property string term: ""
        command: ["pacman", "-Ss", "--", term]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n"), out = []
                for (let i = 0; i < lines.length; i++) {
                    const m = lines[i].match(/^(\S+)\/(\S+)\s+(\S+)(.*)$/)
                    if (!m) continue
                    out.push({ repo: m[1], name: m[2], ver: m[3], installed: /\[installed/.test(m[4]), desc: (lines[i + 1] ?? "").trim() })
                }
                const t = pac.term.toLowerCase()
                out.sort((a, b) => (b.name === t) - (a.name === t) || (b.name.startsWith(t)) - (a.name.startsWith(t)) || a.name.length - b.name.length)
                root.pkgFor = pac.term
                root.pkgs = out.slice(0, 40)
            }
        }
    }

    // :emoji -> Noctalia's emoji table (read-only)
    FileView { id: emojiFile; path: Quickshell.env("HOME") + "/.local/opt/noctalia-kde/share/noctalia/assets/emoji.json"; blockLoading: false }
    property var emoji: []
    readonly property bool wantEmoji: query.trim().startsWith(":")
    onWantEmojiChanged: if (wantEmoji && !emoji.length) { try { emoji = JSON.parse(emojiFile.text()) } catch (e) { emoji = [] } }

    // #keys -> scripts/keybinds.py (parses the Lua config)
    property var binds: []
    readonly property bool wantBinds: query.trim().startsWith("#")
    onWantBindsChanged: if (wantBinds) keys.running = true
    Process {
        id: keys
        command: ["python3", Quickshell.shellPath("scripts/keybinds.py")]
        stdout: StdioCollector { onStreamFinished: { try { root.binds = JSON.parse(text) } catch (e) {} } }
    }

    readonly property var results: {
        const q = query.trim()
        const out = []
        if (q.startsWith(">")) {
            const c = q.slice(1).trim()
            out.push({ kind: "cmd", name: c ? "Run  " + c : "Type a command", sub: "in a terminal", cmd: c, glyph: "\uf120" })
            return out
        }
        if (q.startsWith("?")) {
            const w = q.slice(1).trim()
            out.push({ kind: "web", name: w ? "Search  " + w : "Type to search the web", sub: Config.engine().name, url: Config.engine().url + encodeURIComponent(w), glyph: "\uf0ac" })
            return out
        }
        if (q.startsWith(":")) {
            const e = q.slice(1).trim().toLowerCase()
            if (!e) { out.push({ kind: "hint", name: "Type to find an emoji", sub: "enter copies it", glyph: "\uf118" }); return out }
            for (const x of emoji) {
                const hit = x.name.startsWith(e) ? 3 : x.name.includes(e) ? 2 : (x.keywords ?? []).some(k => k.startsWith(e)) ? 1 : 0
                if (hit) out.push({ kind: "emoji", score: hit, name: x.emoji + "   " + x.name, sub: (x.keywords ?? []).join(", "), value: x.emoji, glyph: "" })
            }
            out.sort((a, b) => b.score - a.score)
            return out.slice(0, 60)
        }
        if (q.startsWith("!")) {
            const t = q.slice(1).trim()
            if (t.length < 2) { out.push({ kind: "hint", name: "Search packages", sub: "pacman -Ss  ·  enter installs in a terminal", glyph: "\uf487" }); return out }
            if (root.pkgFor !== t) out.push({ kind: "hint", name: "Searching…", sub: "pacman -Ss " + t, glyph: "\uf487" })
            for (const p of root.pkgs) out.push({ kind: "pkg", name: p.name + "  " + p.ver + (p.installed ? "  ·  installed" : ""),
                                                  sub: p.repo + "  ·  " + p.desc, pkg: p.name, installed: p.installed, glyph: "\uf487" })
            return out
        }
        if (q.startsWith("#")) {
            const k = q.slice(1).trim().toLowerCase()
            for (const b of binds) {
                const hay = (b.keys + " " + b.action + " " + b.note + " " + b.submap).toLowerCase()
                if (!k || k.split(/\s+/).every(w => hay.includes(w)))
                    out.push({ kind: "bind", name: b.keys, sub: (b.submap ? "[" + b.submap + "]  " : "") + b.action + (b.note ? "  ·  " + b.note : ""), glyph: "\uf11c" })
            }
            if (!binds.length) out.push({ kind: "hint", name: "Reading hyprland.lua…", sub: "", glyph: "\uf11c" })
            return out
        }
        // +text -> note
        if (q.startsWith("+")) {
            const n = q.slice(1).trim()
            out.push({ kind: "note", name: n ? "Add note:  " + n : "Type a note", sub: Notes.open + " open notes  ·  enter saves", text: n, glyph: "\uf249" })
            return out
        }
        // timers: "25m", "1h30", "1:30", "t 10"; "sw" = stopwatch
        const ms = Timers.parse(q)
        if (ms > 0 && ms <= 24 * 3600000) {
            const end = new Date(Date.now() + ms)
            out.push({ kind: "timer", ms: ms, name: "Start a " + Timers.nice(ms) + " timer", sub: "ends at " + Qt.formatTime(end, "h:mm AP") + "  ·  click it on the pill to pause, right-click cancels", glyph: "\uf253" })
        }
        if (/^(sw|stopwatch)$/i.test(q)) out.push({ kind: "stopwatch", name: "Start a stopwatch", sub: "shows on the pill", glyph: "\uf2f2" })

        const m = q.startsWith("=") ? q.slice(1).trim() : q
        if (q.startsWith("=") || Calc.looksLikeMath(m)) {
            const v = Calc.evaluate(m)
            if (v !== null) out.push({ kind: "calc", name: String(v), sub: m + "  ·  enter copies", value: String(v), glyph: "\uf1ec" })
            else if (q.startsWith("=") && m) {
                if (root.qalcFor === m && root.qalcOut) {
                    const val = root.qalcOut.replace(/^.*?=\s*/, "").replace(/^approx\.\s*/, "")
                    out.push({ kind: "calc", name: root.qalcOut.includes("=") ? val : root.qalcOut, sub: m + "  ·  qalc  ·  enter copies", value: val, glyph: "\uf1ec" })
                } else out.push({ kind: "hint", name: "…", sub: "qalc " + m, glyph: "\uf1ec" })
            }
            if (q.startsWith("=")) return out
        }

        const ql = q.toLowerCase()
        const scored = []
        if (ql && ("glory settings".includes(ql) || "settings".startsWith(ql) || "preferences".startsWith(ql)))
            scored.push([110, { kind: "settings", name: "GLORY Settings", sub: "pill, modules, weather, spotlight, activities, wallpaper", glyph: "\uf013" }])
        // open windows: jump to them
        if (ql && Config.s.searchWindows) for (const t of Hyprland.toplevels.values) {
            const title = t.title ?? "", cls = t.lastIpcObject?.class ?? t.wayland?.appId ?? ""
            const tl = title.toLowerCase(), cl = cls.toLowerCase()
            let s = cl.startsWith(ql) ? 85 : tl.includes(ql) ? 55 : cl.includes(ql) ? 50 : 0
            if (s > 0) scored.push([s, { kind: "win", name: title || cls, sub: "window  ·  " + cls + "  ·  workspace " + (t.workspace?.name ?? "?"),
                                         icon: DesktopEntries.heuristicLookup(cls)?.icon ?? cls.toLowerCase(), top: t }])
        }
        const extras = [
            { k: "shazam", words: "what song is this shazam recognize music identify", name: "Shazam this song", sub: "listens to your speakers for 7 s", glyph: "\uf001" },
            { k: "notes", words: "notes todo list", name: "Notes", sub: Notes.open + " open", glyph: "\uf249" },
            { k: "wallhaven", words: "wallhaven wallpaper download browse", name: "Browse Wallhaven", sub: "download wallpapers straight onto a screen", glyph: "\uf03e" },
            { k: "shelf", words: "shelf files dropped", name: "Shelf", sub: Shelf.items.length + " files", glyph: "\uf187" }
        ]
        if (ql.length >= 3) for (const x of extras) if (x.words.includes(ql) || x.name.toLowerCase().includes(ql))
            scored.push([95, { kind: x.k, name: x.name, sub: x.sub, glyph: x.glyph }])
        const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay)
        for (const a of apps) {
            const n = a.name.toLowerCase()
            let s = 0
            if (!ql) s = 1
            else if (n.startsWith(ql)) s = 100 - n.length * 0.1
            else if (n.includes(ql)) s = 60
            else if ((a.genericName ?? "").toLowerCase().includes(ql)) s = 40
            else if ((a.keywords ?? []).join(" ").toLowerCase().includes(ql)) s = 30
            else if (subseq(ql, n)) s = 15
            if (s > 0) scored.push([s, { kind: "app", name: a.name, sub: a.comment || a.genericName || "", icon: a.icon, entry: a }])
        }
        scored.sort((x, y) => y[0] - x[0] || x[1].name.localeCompare(y[1].name))
        for (const [, r] of scored) out.push(r)
        return out
    }
    function subseq(q, s) { let i = 0; for (const c of s) if (c === q[i]) i++; return i === q.length }
    property int sel: 0
    onResultsChanged: sel = 0

    function activate(r) {
        if (!r || r.kind === "hint") return
        if (r.kind === "app") r.entry.execute()
        else if (r.kind === "win") { if (r.top?.wayland) r.top.wayland.activate() }
        else if (r.kind === "calc" || r.kind === "emoji") Quickshell.execDetached(["wl-copy", r.value])
        else if (r.kind === "web" && r.url) Quickshell.execDetached(["xdg-open", r.url])
        else if (r.kind === "cmd" && r.cmd) Quickshell.execDetached([Config.s.terminal || "kitty", "sh", "-c", r.cmd + "; echo; read -p 'press enter' x"])
        else if (r.kind === "pkg") Quickshell.execDetached([Config.s.terminal || "kitty", "sh", "-c", (r.installed ? "pacman -Qi " : "sudo pacman -S ") + r.pkg + "; echo; read -p 'press enter' x"])
        else if (r.kind === "timer") Timers.startTimer(r.ms)
        else if (r.kind === "stopwatch") Timers.startStopwatch()
        else if (r.kind === "bind") return
        else if (r.kind === "settings") { Desk.pillState = "settings"; return }
        else if (r.kind === "notes") { Desk.pillState = "notes"; return }
        else if (r.kind === "shelf") { Desk.pillState = "shelf"; return }
        else if (r.kind === "note") { Notes.add(r.text); if (!r.text) return }
        else if (r.kind === "shazam") Recognize.start()
        else if (r.kind === "wallhaven") { Desk.pickerTab = "wallhaven"; Desk.pickerOpen = true }
        done()
    }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(12)

        Item {
            width: parent.width; height: Theme.px(20)
            Text { text: "Spotlight"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } anchors.verticalCenter: parent.verticalCenter }
            Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: root.results.length ? (root.sel + 1) + " / " + root.results.length : "0"
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
        }

        Rectangle {
            width: parent.width; height: Theme.px(36); radius: Theme.px(10)
            color: Theme.pitchCard
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: Theme.px(12); rightMargin: Theme.px(12) }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.pillText
                selectionColor: Theme.primary
                font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                clip: true
                onTextChanged: root.query = text
                Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter
                    text: "apps, windows · 25m · =5mi to km · :emoji · !pkg · #keys · ?web · >cmd"; color: Theme.pillDim; font: input.font }
                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier
                    if (e.key === Qt.Key_Escape) { root.done(); e.accepted = true }
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab || (e.key === Qt.Key_N && ctrl)) { root.sel = Math.min(root.results.length - 1, root.sel + 1); e.accepted = true }
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (e.key === Qt.Key_P && ctrl)) { root.sel = Math.max(0, root.sel - 1); e.accepted = true }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.activate(root.results[root.sel]); e.accepted = true }
                }
            }
        }

        ListView {
            id: list
            width: parent.width
            height: Math.min(count, 7) * Theme.px(48)
            model: root.results
            currentIndex: root.sel
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 90
            highlight: Rectangle { radius: Theme.px(10); color: Theme.pitchCard }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: list.width; height: Theme.px(48)
                Row {
                    anchors { left: parent.left; leftMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(12)
                    Rectangle {
                        width: Theme.px(28); height: width; radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.07)
                        anchors.verticalCenter: parent.verticalCenter
                        IconImage { anchors.centerIn: parent; implicitSize: Theme.px(22); visible: row.modelData.kind === "app" || row.modelData.kind === "win"
                            source: Quickshell.iconPath(row.modelData.icon ?? "", "application-x-executable") }
                        Glyph { anchors.centerIn: parent; visible: row.modelData.kind !== "app" && row.modelData.kind !== "win"; text: row.modelData.glyph ?? ""; size: Theme.px(13); color: Theme.primary }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: list.width - Theme.px(70)
                        Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.name; color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Medium } }
                        Text { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: row.modelData.sub; color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    }
                }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: root.sel = row.index; onClicked: root.activate(row.modelData) }
            }
        }
    }
}
