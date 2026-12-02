import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services

// Spotlight state of the pill: title + count, search field, app list.
// Prefixes: = math/units (qalc) · ? web · > terminal · : emoji · ! packages · # keybinds ·
// ; clipboard history; durations (25m, 1h30, 1:30) start a timer, "sw" a stopwatch. (ChillPill-style layout.)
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
    FileView { id: emojiFile; path: Quickshell.env("HOME") + "/.local/opt/noctalia-kde/share/noctalia/assets/emoji.json"; blockLoading: false; printErrors: false }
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

    // honeycomb only when everything listed is an app/window (plain app search)
    readonly property bool hexOn: Config.s.spotStyle === "hex" && results.length > 0
        && results.filter(r => r.kind === "app" || r.kind === "win").length * 2 >= results.length
    // ---- providers: one small function per prefix; each takes the trimmed query and returns rows ----
    readonly property var providers: ({
        // >  run a command in a terminal
        ">": q => {
            const out = []
            const c = q.slice(1).trim()
            out.push({ kind: "cmd", name: c ? "Run  " + c : "Type a command", sub: "in a terminal", cmd: c, glyph: "\uf120" })
            return out
        },

        // ?  web search
        "?": q => {
            const out = []
            const w = q.slice(1).trim()
            out.push({ kind: "web", name: w ? "Search  " + w : "Type to search the web", sub: Config.engine().name, url: Config.engine().url + encodeURIComponent(w), glyph: "\uf0ac" })
            return out
        },

        // ;  clipboard history
        ";": q => {
            const out = []
            const t = q.slice(1).trim().toLowerCase()
            const hits = Clipboard.history.filter(h => !t || h.preview.toLowerCase().includes(t) || h.value.toLowerCase().includes(t))
            if (!hits.length) {
                out.push({ kind: "hint", name: Clipboard.history.length ? "No clipboard entry matches" : "Clipboard history is empty",
                           sub: Config.s.clipHist ? "copy something first" : "enable it in Settings → Pill", glyph: "\uf0ea" })
                return out
            }
            for (const h of hits) out.push({ kind: "clip", name: h.preview, sub: "clipboard  ·  enter copies", value: h.value, glyph: "\uf0ea" })
            return out
        },

        // :  emoji
        ":": q => {
            const out = []
            if (!emoji.length) { out.push({ kind: "hint", name: "Emoji table unavailable", sub: "needs Noctalia assets/emoji.json", glyph: "\uf118" }); return out }
            const e = q.slice(1).trim().toLowerCase()
            if (!e) { out.push({ kind: "hint", name: "Type to find an emoji", sub: "enter copies it", glyph: "\uf118" }); return out }
            for (const x of emoji) {
                const hit = x.name.startsWith(e) ? 3 : x.name.includes(e) ? 2 : (x.keywords ?? []).some(k => k.startsWith(e)) ? 1 : 0
                if (hit) out.push({ kind: "emoji", score: hit, name: x.emoji + "   " + x.name, sub: (x.keywords ?? []).join(", "), value: x.emoji, glyph: "" })
            }
            out.sort((a, b) => b.score - a.score)
            return out.slice(0, 60)
        },

        // !  packages (pacman)
        "!": q => {
            const out = []
            const t = q.slice(1).trim()
            if (t.length < 2) { out.push({ kind: "hint", name: "Search packages", sub: "pacman -Ss  ·  enter installs in a terminal", glyph: "\uf487" }); return out }
            if (root.pkgFor !== t) out.push({ kind: "hint", name: "Searching…", sub: "pacman -Ss " + t, glyph: "\uf487" })
            for (const p of root.pkgs) out.push({ kind: "pkg", name: p.name + "  " + p.ver + (p.installed ? "  ·  installed" : ""),
                                                  sub: p.repo + "  ·  " + p.desc, pkg: p.name, installed: p.installed, glyph: "\uf487" })
            return out
        },

        // #  keybinds
        "#": q => {
            const out = []
            const k = q.slice(1).trim().toLowerCase()
            for (const b of binds) {
                const hay = (b.keys + " " + b.action + " " + b.note + " " + b.submap).toLowerCase()
                if (!k || k.split(/\s+/).every(w => hay.includes(w)))
                    out.push({ kind: "bind", name: b.keys, sub: (b.submap ? "[" + b.submap + "]  " : "") + b.action + (b.note ? "  ·  " + b.note : ""), glyph: "\uf11c" })
            }
            if (!binds.length) out.push({ kind: "hint", name: "Reading hyprland.lua…", sub: "", glyph: "\uf11c" })
            return out
        },

        // @  ask Claude
        "@": q => {
            const out = []
            const a = q.slice(1).trim()
            out.push({ kind: "ask", name: a ? "Ask Claude:  " + a : "Ask Claude anything", sub: Ask.turns.length ? "enter asks  ·  continues the last chat (ctrl+n in the chat starts over)" : "enter asks  ·  answer streams into the pill", text: a, glyph: "\uf27a" })
            return out
        },

        // +  quick note
        "+": q => {
            const out = []
            const n = q.slice(1).trim()
            out.push({ kind: "note", name: n ? "Add note:  " + n : "Type a note", sub: Notes.open + " open notes  ·  enter saves", text: n, glyph: "\uf249" })
            return out
        }
    })

    // ---- sections: rows of one kind sit together under a header ----
    function sectionOf(r) {
        switch (r.kind) {
        case "app": return "Apps"
        case "win": return "Windows"
        case "calc": return "Calculator"
        case "clip": return "Clipboard"
        case "emoji": return "Emoji"
        case "pkg": return "Packages"
        case "bind": return "Keybinds"
        case "hint": return ""
        case "web": case "cmd": case "ask": case "note": return "Quick"
        default: return "Actions"
        }
    }
    // group by section (ordered by each group's best row), keeping the scored order inside a group.
    // With nothing typed, the apps you open most come first under "Frequent".
    function decorate(rows, q) {
        const frequent = q === "" ? rows.filter(r => r.kind === "app" && Frecency.score(r.entry.id) >= 0.5).slice(0, 6) : []
        const fset = new Set(frequent)
        const groups = [], by = {}
        for (const r of rows) {
            const sec = fset.has(r) ? "Frequent" : sectionOf(r)
            if (!(sec in by)) { by[sec] = []; groups.push(sec) }
            by[sec].push(Object.assign({ section: sec }, r))
        }
        if (by["Frequent"]) groups.splice(groups.indexOf("Frequent"), 1), groups.unshift("Frequent")
        return groups.reduce((a, g) => a.concat(by[g]), [])
    }

    // everything without a prefix: focus, timers, maths, settings, open windows, apps
    function general(q) {
        const out = []
        // focus mode: "focus", "focus 45"
        const fm = q.match(/^focus(?:\s+(\d+)\s*(?:m|min)?)?$/i)
        if (fm) {
            const mins = fm[1] ? +fm[1] : Config.s.focusMin
            out.push(Focus.active ? { kind: "focus", min: 0, name: "Stop focus", sub: (Focus.item ? Timers.text(Focus.item) + " left" : "") + "  ·  Silent goes back how it was", glyph: "\uf06e" }
                                  : { kind: "focus", min: mins, name: "Focus for " + mins + " min", sub: "Silent on, break nags paused, other screens dim", glyph: "\uf06e" })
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
            { k: "rec", words: "record screen recording capture video region", name: Rec.busy ? "Stop recording" : "Record a region", sub: Rec.busy ? Rec.clock(Rec.secs) : "drag a box on " + Rec.monitor, glyph: "\uf03d" },
            { k: "recscreen", words: "record whole screen recording capture video monitor", name: "Record the whole screen", sub: Rec.monitor, glyph: "\uf03d" },
            { k: "lock", words: "lock screen secure away", name: "Lock the screen", sub: "password to get back in", glyph: "\uf023" },
            { k: "caffeine", words: "caffeine awake sleep idle inhibit stay", name: Caffeine.on ? "Caffeine off" : "Caffeine on", sub: "keep the screen awake", glyph: "\uf0f4" },
            { k: "night", words: "night light warm blue filter redshift temperature", name: NightLight.active ? "Night light off" : "Night light on", sub: Config.s.nightK + " K", glyph: "\uf186" },
            { k: "color", words: "color colour picker eyedropper hex pipette", name: "Pick a colour", sub: "click anywhere, copies the hex", glyph: "\uf1fb" },
            { k: "tuner", words: "equalizer eq tuner audio sound bass treble", name: "Audio tuner", sub: Eq.enabled ? "EasyEffects  ·  " + Eq.current : "EasyEffects presets", glyph: "\uf1de" },
            { k: "shelf", words: "shelf files dropped", name: "Shelf", sub: Shelf.items.length + " files", glyph: "\uf187" },
            { k: "screentime", words: "screen time usage apps today hours focused", name: "Screen time", sub: ScreenTime.loaded ? ScreenTime.fmt(ScreenTime.total(0)) + " today" : "counting the focused app", glyph: "\uf017" },
            { k: "clips", words: "clipboard copied history images paste", name: "Clipboard history", sub: Clipboard.history.length + " items", glyph: "\uf0ea" },
            { k: "net", words: "network wifi bluetooth ethernet connection connect", name: "Network", sub: "Wired, Wi-Fi and Bluetooth", glyph: "\uf1eb" }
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
            if (s > 0) s += Frecency.boost(a.id)              // used a lot / lately: floats up
            if (s > 0) scored.push([s, { kind: "app", name: a.name, sub: a.comment || a.genericName || "", icon: a.icon, entry: a }])
        }
        scored.sort((x, y) => y[0] - x[0] || x[1].name.localeCompare(y[1].name))
        for (const [, r] of scored) out.push(r)
        return out
    }

    readonly property var results: {
        const q = query.trim()
        const p = providers[q.charAt(0)]
        return decorate(p ? p(q) : general(q), q)
    }
    function subseq(q, s) { let i = 0; for (const c of s) if (c === q[i]) i++; return i === q.length }
    property int sel: 0
    onResultsChanged: sel = 0

    function activate(r) {
        if (!r || r.kind === "hint") return
        if (r.kind === "app") { Frecency.bump(r.entry.id); r.entry.execute() }
        else if (r.kind === "win") { if (r.top?.wayland) r.top.wayland.activate() }
        else if (r.kind === "calc" || r.kind === "emoji") Quickshell.execDetached(["wl-copy", r.value])
        else if (r.kind === "clip") { Clipboard.copy(r.value); done(); return }
        else if (r.kind === "web" && r.url) Quickshell.execDetached(["xdg-open", r.url])
        else if (r.kind === "cmd" && r.cmd) Quickshell.execDetached([Config.s.terminal || "kitty", "sh", "-c", r.cmd + "; echo; read -p 'press enter' x"])
        else if (r.kind === "pkg") Quickshell.execDetached([Config.s.terminal || "kitty", "sh", "-c", (r.installed ? "pacman -Qi " : "sudo pacman -S ") + r.pkg + "; echo; read -p 'press enter' x"])
        else if (r.kind === "focus") { r.min > 0 ? Focus.start(r.min) : Focus.stop() }
        else if (r.kind === "timer") Timers.startTimer(r.ms)
        else if (r.kind === "stopwatch") Timers.startStopwatch()
        else if (r.kind === "bind") return
        else if (r.kind === "settings") { Desk.pillState = "settings"; return }
        else if (r.kind === "notes") { Desk.pillState = "notes"; return }
        else if (r.kind === "screentime") { Desk.pillState = "screentime"; return }
        else if (r.kind === "clips") { Desk.pillState = "clips"; return }
        else if (r.kind === "net") { Desk.pillState = "net"; return }
        else if (r.kind === "tuner") { Desk.pillState = "tuner"; return }
        else if (r.kind === "lock") { done(); Lock.lock(); return }
        else if (r.kind === "caffeine") { Caffeine.toggle(); done(); return }
        else if (r.kind === "night") { NightLight.toggle(); done(); return }
        else if (r.kind === "color") { done(); Shots.pickColor(); return }
        else if (r.kind === "rec") { done(); Rec.toggle("region"); return }
        else if (r.kind === "recscreen") { done(); Rec.toggle("screen"); return }
        else if (r.kind === "ask") { if (r.text) Ask.ask(r.text); Desk.launcherOpen = false; Desk.pillState = "ask"; return }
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
                    text: "apps, windows · 25m · =5mi to km · :emoji · ;clip · !pkg · #keys · ?web · >cmd"; color: Theme.pillDim; font: input.font }
                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier
                    if (e.key === Qt.Key_Escape) { root.done(); e.accepted = true }
                    else if (root.hexOn && e.key === Qt.Key_Right) { root.sel = Math.min(root.results.length - 1, root.sel + 1); e.accepted = true }
                    else if (root.hexOn && e.key === Qt.Key_Left) { root.sel = Math.max(0, root.sel - 1); e.accepted = true }
                    else if (root.hexOn && e.key === Qt.Key_Down) { root.sel = Math.min(root.results.length - 1, root.sel + hex.cols); e.accepted = true }
                    else if (root.hexOn && e.key === Qt.Key_Up) { root.sel = Math.max(0, root.sel - hex.cols); e.accepted = true }
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab || (e.key === Qt.Key_N && ctrl)) { root.sel = Math.min(root.results.length - 1, root.sel + 1); e.accepted = true }
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (e.key === Qt.Key_P && ctrl)) { root.sel = Math.max(0, root.sel - 1); e.accepted = true }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.activate(root.results[root.sel]); e.accepted = true }
                }
            }
        }

        // ---- honeycomb (Settings → Spotlight → Look = Hex; idea: skwd HexDelegate, MIT) ----
        Item {
            id: hex
            visible: root.hexOn
            width: parent.width
            readonly property int cols: 6
            readonly property real r: Theme.px(27)                 // hex circumradius, pointy-top
            readonly property real hw: r * 1.7320508               // hex width
            readonly property real rowH: r * 1.5
            readonly property int rows: Math.ceil(root.results.length / cols)
            readonly property int shownRows: Math.min(rows, 3)
            height: visible ? (shownRows - 1) * rowH + r * 2 + Theme.px(24) : 0
            clip: true
            // parallax: the comb drifts away from the cursor a little
            property real px: 0; property real py: 0
            Behavior on px { SpringAnimation { spring: 3; damping: 0.4 } }
            Behavior on py { SpringAnimation { spring: 3; damping: 0.4 } }
            HoverHandler { id: hexHov
                onPointChanged: { hex.px = -(point.position.x / hex.width - 0.5) * Theme.px(10); hex.py = -(point.position.y / Math.max(1, hex.height) - 0.5) * Theme.px(6) }
                onHoveredChanged: if (!hovered) { hex.px = 0; hex.py = 0 } }
            readonly property int selRow: Math.floor(root.sel / cols)
            property real scrollRow: Math.max(0, Math.min(rows - shownRows, selRow - 1))
            Behavior on scrollRow { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Item {
                id: comb
                x: (hex.width - (hex.cols + 0.5) * hex.hw) / 2 + hex.px
                y: Theme.px(12) - hex.scrollRow * hex.rowH + hex.py
                Repeater {
                    model: root.hexOn ? root.results : []
                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property int rr: Math.floor(index / hex.cols)
                        readonly property int cc: index % hex.cols
                        readonly property bool on: index === root.sel
                        width: hex.hw; height: hex.r * 2
                        x: cc * hex.hw + (rr % 2 ? hex.hw / 2 : 0)
                        y: rr * hex.rowH
                        z: on ? 10 : 0
                        scale: on ? 1.14 : hm.containsMouse ? 1.05 : 0.94
                        Behavior on scale { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.002 } }
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                fillColor: cell.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Theme.pitchCard
                                strokeColor: cell.on ? Theme.primary : Qt.rgba(1, 1, 1, 0.08); strokeWidth: cell.on ? 2 : 1
                                joinStyle: ShapePath.RoundJoin
                                readonly property real w: cell.width
                                readonly property real h: cell.height
                                startX: cell.width / 2; startY: 1
                                PathLine { x: cell.width - 1; y: cell.height * 0.25 }
                                PathLine { x: cell.width - 1; y: cell.height * 0.75 }
                                PathLine { x: cell.width / 2; y: cell.height - 1 }
                                PathLine { x: 1; y: cell.height * 0.75 }
                                PathLine { x: 1; y: cell.height * 0.25 }
                                PathLine { x: cell.width / 2; y: 1 }
                            }
                        }
                        readonly property bool isApp: cell.modelData.kind === "app" || cell.modelData.kind === "win"
                        IconImage { anchors.centerIn: parent; implicitSize: hex.r * 0.95; visible: cell.isApp
                            source: Quickshell.iconPath(cell.modelData.icon ?? "", "application-x-executable") }
                        Glyph { anchors.centerIn: parent; visible: !cell.isApp; text: cell.modelData.glyph ?? ""; size: hex.r * 0.55; color: Theme.primary }
                        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true
                            onEntered: root.sel = cell.index; onClicked: root.activate(cell.modelData) }
                    }
                }
            }
        }
        Text {
            visible: root.hexOn
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: root.results[root.sel]?.name ?? ""
            color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Medium }
        }

        ListView {
            id: list
            visible: !root.hexOn
            width: parent.width
            height: visible ? Math.min(contentHeight, Theme.px(48) * 7 + Theme.px(24) * 2) : 0
            model: root.results
            // headers only when there is more than one kind of row
            section.property: root.results.length && root.results.some(r => r.section !== root.results[0].section) ? "section" : ""
            section.delegate: Item {
                width: list.width; height: Theme.px(24)
                Text { anchors { left: parent.left; leftMargin: Theme.px(10); bottom: parent.bottom; bottomMargin: Theme.px(3) }
                    text: section.toUpperCase(); color: Theme.pillDim; visible: section !== ""
                    font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.4) } }
            }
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
