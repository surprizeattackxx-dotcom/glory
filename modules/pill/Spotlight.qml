import QtQuick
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

    // :emoji -> bundled emoji table (core/emoji.json)
    FileView {
        id: emojiFile
        path: Qt.resolvedUrl("../../core/emoji.json")
        blockLoading: false
        printErrors: false
        onLoaded: { try { root.emoji = JSON.parse(text()) } catch (e) { root.emoji = [] } }
    }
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
            if (!emoji.length) { out.push({ kind: "hint", name: "Emoji table unavailable", sub: "missing core/emoji.json", glyph: "\uf118" }); return out }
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

        // ~  every switch in one list; Enter flips the one you pick
        "~": q => {
            const f = q.slice(1).trim().toLowerCase()
            return Toggles.list.filter(t => !f || t.name.toLowerCase().indexOf(f) >= 0).map(t => ({ kind: "toggle", name: t.name + "  ·  " + (t.on ? "on" : "off"), sub: t.sub, text: t.key, glyph: t.on ? "\uf205" : "\uf204" }))
        },

        // /  tell the desktop what to do (Claude picks from a fixed set of controls; you can undo within 10 s)
        "/": q => {
            const a = q.slice(1).trim()
            const out = []
            if (/^(use|agent|model|switch)$/i.test(a) || /^(use|agent|model|switch)\s+/i.test(a)) {
                const f = a.replace(/^\S+\s*/, "").toLowerCase()
                const rows = Agent.choices.filter(c => !f || c.name.toLowerCase().indexOf(f) >= 0 || c.id.indexOf(f) >= 0)
                return rows.map(c => ({ kind: "agentuse", name: (c.id === Agent.activeId ? "\u2713  " : "") + c.name, sub: c.sub + (c.id === Agent.activeId ? "  ·  current" : ""), text: c.id, glyph: c.backend === "agy" ? "\uf1d8" : "\uf0d0" }))
            }
            const ev = a.match(/^every\s+(.+)$/i)
            if (ev) { const ok = /^\S+\s+\d{1,2}:\d{2}\s+\S/.test(ev[1]); return [{ kind: ok ? "routineadd" : "noop", name: ok ? "Add routine:  " + ev[1] : "every <daily|weekdays|weekends|mon,wed> <HH:MM> <task>",
                sub: ok ? "Runs as a background task (web search only) and saves the answer to your Shelf" : "e.g.  / every weekdays 08:00 brief me on today's tech news", text: ev[1], glyph: "\uf017" }] }
            const rt = a.match(/^routines?(?:\s+(delete|pause))?$/i)
            if (rt) {
                const mode = (rt[1] || "").toLowerCase()
                const rows = Routines.items.map(r => ({ kind: mode === "delete" ? "routinedel" : mode === "pause" ? "routinepause" : "routinerun",
                    name: (mode === "delete" ? "Delete:  " : mode === "pause" ? (r.on ? "Pause:  " : "Resume:  ") : "Run now:  ") + r.task, sub: Routines.daysText(r.days) + " " + r.time + "  ·  " + Routines.status(r), text: r.id, glyph: "\uf017" }))
                return rows.length ? rows : [{ kind: "noop", name: "No routines yet", sub: "/ every weekdays 08:00 <task>", text: "", glyph: "\uf017" }]
            }
            if (/^tasks?$/i.test(a)) {
                const rows = []
                if (Agent.bgBusy) rows.push({ kind: "bgcancel", name: "Cancel:  " + Agent.bgTask, sub: "running now", text: "", glyph: "\uf05e" })
                Agent.bgQueue.forEach((q, i) => rows.push({ kind: "bgunqueue", name: "Remove from queue:  " + q.task, sub: "waiting", text: String(i), glyph: "\uf05e" }))
                return rows.length ? rows : [{ kind: "noop", name: "No background tasks", sub: "/ bg <task>  ·  / every weekdays 08:00 <task>", text: "", glyph: "\uf0d0" }]
            }
            if (/^(brief|day|morning)$/i.test(a)) return [{ kind: "brief", name: "Day brief", sub: "Claude summarises your calendar, weather, unread notifications, routines and crashes (notification titles only, never bodies)", text: "", glyph: "\uf0f3" }]
            if (/^usage$/i.test(a)) {
                Usage.refresh()
                return [{ kind: "noop", name: "Today:  " + Usage.line(Usage.data.today || {}), sub: Usage.models(Usage.data.today || {}) || "Claude Code on this machine", text: "", glyph: "\uf080" },
                        { kind: "noop", name: "7 days:  " + Usage.line(Usage.data.week || {}), sub: (Usage.models(Usage.data.week || {}) || "") + "  ·  what you spent, not what is left (Claude doesn't expose that)", text: "", glyph: "\uf080" }]
            }
            const ly = a.match(/^layouts?(?:\s+(save|delete)(?:\s+(.+))?)?$/i)
            if (ly) {
                const mode = (ly[1] || "").toLowerCase()
                if (mode === "save") return [{ kind: ly[2] ? "laysave" : "noop", name: ly[2] ? "Save layout as \"" + ly[2].trim() + "\"" : "layout save <name>", sub: "Remembers which workspace and monitor each window is on (and size/position for floating ones)", text: (ly[2] || "").trim(), glyph: "\uf2d2" }]
                const rows = Layouts.names.map(n => ({ kind: mode === "delete" ? "laydel" : "layrestore", name: (mode === "delete" ? "Delete:  " : "Restore:  ") + n,
                    sub: Layouts.layouts[n].windows.length + " windows  ·  saved " + Qt.formatDateTime(new Date(Layouts.layouts[n].at), "MMM d h:mm ap"), text: n, glyph: "\uf2d2" }))
                return rows.length ? rows : [{ kind: "noop", name: "No saved layouts", sub: "/ layout save <name>", text: "", glyph: "\uf2d2" }]
            }
            const cr = a.match(/^crash(?:es)?(?:\s+(mute|unmute)\s+(.+))?$/i)
            if (cr && cr[1]) return [{ kind: "crashmute", name: (cr[1] === "mute" ? "Mute crash alerts for " : "Unmute crash alerts for ") + cr[2].trim(), sub: "", text: cr[1] + " " + cr[2].trim(), glyph: "\uf1f6" }]
            if (cr) return Crash.items.length ? Crash.items.map(c => ({ kind: "crashdiag", name: "Diagnose:  " + c.name + "  ·  " + c.sig, sub: Crash.ago(c.ts) + "  ·  sends only the stack trace and a few facts to Claude, never the core file" + (Crash.muted.indexOf(c.name) >= 0 ? "  ·  muted" : ""), text: c.pid, glyph: "\uf188" }))
                : [{ kind: "noop", name: "No crashes recorded", sub: "Crash notices appear here and as a popup", text: "", glyph: "\uf188" }]
            const bgm = a.match(/^(?:bg|background) (.+)$/i)
            if (bgm) return [{ kind: "agentbg", name: "Run in the background:  " + bgm[1].trim(), sub: "Claude with web search only (no desktop access)  ·  the result lands in your Shelf", text: bgm[1].trim(), glyph: "\uf0d0" }]
            if (/^clip/i.test(a)) return Object.keys(Agent.clipActs).map(k => ({ kind: "agentclip", name: "Clipboard:  " + k, sub: "Sends what you have copied to Claude, only because you picked this", text: k, glyph: "\uf0ea" }))
            if (/^(undo|history|changes)/i.test(a)) {
                const h = Confirm.history.map((e, i) => ({ kind: e.kept && !e.undone ? "agentundo" : "noop", idx: i,
                    name: (e.kept && !e.undone ? "Undo:  " : e.undone ? "Undone:  " : "Reverted:  ") + e.title,
                    sub: (e.lines || []).slice(0, 3).join("  ·  "), text: String(i), glyph: "\uf0e2" }))
                return h.length ? h : [{ kind: "noop", name: "No changes yet", sub: "Agent changes you keep appear here and can be undone later", text: "", glyph: "\uf0e2" }]
            }
            const sv = a.match(/^save(?: as)? (.+)$/i)
            if (sv) return [{ kind: "agentsave", name: "Save the last plan as \u201c" + sv[1].trim() + "\u201d", sub: Agent.lastPlan ? Agent.lastPlan.actions.length + " actions from the last request" : "nothing to save yet, ask for something first", text: sv[1].trim(), glyph: "\uf0c7" }]
            for (const n of Object.keys(Agent.scenes)) if (!a || n.indexOf(a.toLowerCase()) >= 0)
                out.push({ kind: "scene", name: "Scene:  " + n, sub: Agent.scenes[n].length + " actions  ·  no Claude call, reverts in 10 s unless kept", text: n, glyph: "\uf0e7" })
            if (out.length && out[0].text === a.toLowerCase()) return out
            return out.concat([{ kind: "agent", name: a ? "Do:  " + a : "Tell the desktop what to change", sub: "e.g. warmer screen, more bass, volume 40  ·  applies at once, reverts in 10 s unless you press Enter", text: a, glyph: "\uf0d0" }])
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
            { k: "net", words: "network wifi bluetooth ethernet connection connect", name: "Network", sub: "Wired, Wi-Fi and Bluetooth", glyph: "\uf1eb" },
            { k: "tv", words: "tv remote hisense hdmi wake sleep volume", name: "TV Remote", sub: TvRemote.reachable ? (TvRemote.awake ? "Awake" : "Asleep") : "ADB", glyph: "\uf26c" },
            { k: "monitors", words: "monitors displays screens resolution refresh hz scale", name: "Displays", sub: "Scale, refresh rate, enable/disable & TV role", glyph: "\uf108" }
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
        else if (r.kind === "tv") { Desk.pillState = "tv"; return }
        else if (r.kind === "monitors") { Desk.pillState = "monitors"; return }
        else if (r.kind === "tuner") { Desk.pillState = "tuner"; return }
        else if (r.kind === "lock") { done(); Lock.lock(); return }
        else if (r.kind === "caffeine") { Caffeine.toggle(); done(); return }
        else if (r.kind === "night") { NightLight.toggle(); done(); return }
        else if (r.kind === "color") { done(); Shots.pickColor(); return }
        else if (r.kind === "rec") { done(); Rec.toggle("region"); return }
        else if (r.kind === "recscreen") { done(); Rec.toggle("screen"); return }
        else if (r.kind === "agentuse") { Agent.use(r.text); done(); return }
        else if (r.kind === "brief") { Brief.now(); done(); return }
        else if (r.kind === "laysave") { Layouts.save(r.text); done(); return }
        else if (r.kind === "layrestore") { Layouts.restore(r.text); done(); return }
        else if (r.kind === "laydel") { Layouts.remove(r.text); done(); return }
        else if (r.kind === "toggle") { Toggles.flip(r.text); done(); return }
        else if (r.kind === "crashdiag") { Crash.diagnose(r.text); done(); return }
        else if (r.kind === "crashmute") { const p = r.text.split(" "); if (p[0] === "mute") Crash.mute(p.slice(1).join(" ")); else Crash.unmute(p.slice(1).join(" ")); done(); return }
        else if (r.kind === "routineadd") { Routines.add(r.text); done(); return }
        else if (r.kind === "routinerun") { Routines.run(r.text); done(); return }
        else if (r.kind === "routinedel") { Routines.remove(r.text); done(); return }
        else if (r.kind === "routinepause") { Routines.toggle(r.text); done(); return }
        else if (r.kind === "bgcancel") { Agent.bgCancel(); done(); return }
        else if (r.kind === "bgunqueue") { Agent.bgUnqueue(Number(r.text)); done(); return }
        else if (r.kind === "agentbg") { Agent.bg(r.text); done(); return }
        else if (r.kind === "agentclip") { Agent.clip(r.text); done(); return }
        else if (r.kind === "agentundo") { Confirm.undoEntry(Number(r.text)); done(); return }
        else if (r.kind === "noop") { done(); return }
        else if (r.kind === "scene") { Agent.runScene(r.text); done(); return }
        else if (r.kind === "agentsave") { Agent.saveScene(r.text); done(); return }
        else if (r.kind === "agent") { if (r.text) Agent.ask(r.text); done(); return }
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
                Text { visible: !input.text; width: parent.width; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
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

        // ---- honeycomb (Settings → Spotlight → Look = Hex) ----
        SpotlightHex {
            id: hex
            visible: root.hexOn
            results: root.results
            sel: root.sel
            onSelect: idx => root.sel = idx
            onActivateItem: item => root.activate(item)
        }
        Text {
            visible: root.hexOn
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: root.results[root.sel]?.name ?? ""
            color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Medium }
        }

        SpotlightList {
            visible: !root.hexOn
            results: root.results
            sel: root.sel
            onSelect: idx => root.sel = idx
            onActivateItem: item => root.activate(item)
        }
    }
}
