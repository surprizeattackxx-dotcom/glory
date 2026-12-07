pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// "Talk to the desktop" (idea: Omarchy 4's agent-drivable shell). Spotlight "/ warm the screen and bass up".
// Claude gets NO tools and no shell: it only answers with JSON naming actions from the fixed catalog below, and GLORY
// carries them out itself. Every action knows its own undo, so the whole thing runs through Confirm: it is applied
// at once, and reverts after 10 s unless you press Enter.
Singleton {
    id: root
    property bool busy: false
    property string said: ""

    // ---- the catalog: name -> how to describe, validate, apply and undo ----
    readonly property var settingKeys: ({ osd: "bool", wavy: "bool", showWeather: "bool", eqAuto: "bool", dlIsland: "bool",
        shotIsland: "bool", notifIsland: "bool", nightAuto: "bool", rotateMin: "int:0:1440", osdMs: "int:600:6000" })
    readonly property var panels: ["spotlight", "settings", "calendar", "tuner", "notes", "shelf", "screentime", "clips", "net", "control"]

    // returns { label, undo } or null when the action is not allowed
    function prepare(a) {
        if (!a || typeof a.do !== "string") return null
        switch (a.do) {
        case "eq_load": {
            if (typeof a.preset !== "string" || Eq.presets.indexOf(a.preset) < 0) return null
            const old = Eq.current
            return { label: "EQ preset → " + a.preset, run: () => Eq.pick(a.preset), undo: () => { if (old) Eq.load(old) } }
        }
        case "eq_bypass": {
            if (typeof a.on !== "boolean") return null
            const old = Eq.bypassed
            return { label: "EQ " + (a.on ? "bypassed" : "on"), run: () => Eq.setBypass(a.on), undo: () => Eq.setBypass(old) }
        }
        case "nightlight": {
            if (typeof a.on !== "boolean") return null
            const old = NightLight.forced
            return { label: "Night light " + (a.on ? "on" : "off"), run: () => { NightLight.forced = a.on }, undo: () => { NightLight.forced = old } }
        }
        case "night_temp": {
            const k = Math.round(Number(a.k)); if (!(k >= 1500 && k <= 6500)) return null
            const old = Config.s.nightK
            return { label: "Night light temperature → " + k + " K", run: () => { Config.s.nightK = k }, undo: () => { Config.s.nightK = old } }
        }
        case "caffeine": {
            if (typeof a.on !== "boolean") return null
            const old = Caffeine.on
            return { label: "Caffeine " + (a.on ? "on" : "off"), run: () => { Caffeine.on = a.on }, undo: () => { Caffeine.on = old } }
        }
        case "volume": {
            const p = Number(a.percent); if (!(p >= 0 && p <= 150)) return null
            const old = Audio.volume
            return { label: "Volume → " + Math.round(p) + "%", run: () => Audio.set(p / 100), undo: () => Audio.set(old) }
        }
        case "mute": {
            if (typeof a.on !== "boolean" || !Audio.sink?.audio) return null
            const old = Audio.sink.audio.muted
            return { label: a.on ? "Mute" : "Unmute", run: () => { Audio.sink.audio.muted = a.on }, undo: () => { Audio.sink.audio.muted = old } }
        }
        case "setting": {
            const rule = settingKeys[a.key]; if (!rule) return null
            let v = a.value
            if (rule === "bool") { if (typeof v !== "boolean") return null }
            else { const p = rule.split(":"); v = Math.round(Number(v)); if (!(v >= Number(p[1]) && v <= Number(p[2]))) return null }
            const old = Config.s[a.key]
            return { label: a.key + " → " + JSON.stringify(v), run: () => { Config.s[a.key] = v }, undo: () => { Config.s[a.key] = old } }
        }
        case "open": {
            if (panels.indexOf(a.panel) < 0) return null
            return { label: "Open " + a.panel, run: () => { Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen; Desk.pillState = a.panel }, undo: null, keepOpen: true }
        }
        }
        return null
    }

    // ---- scenes: a plan you liked, saved by name and replayed later with no Claude call ----
    property var scenes: ({})                     // { "movie mode": [actions] }
    property var lastPlan: null                   // { say, actions } of the latest plan that went through Confirm
    function saveScenes() { sceneFile.setText(JSON.stringify(scenes, null, 1)) }
    function saveScene(name) {
        name = (name || "").trim().toLowerCase().slice(0, 40)
        if (!name || !lastPlan || !lastPlan.actions.length) return false
        const s = Object.assign({}, scenes); s[name] = lastPlan.actions; scenes = s; saveScenes()
        Island.splash("\uf0c7", "Scene saved", name, "ok", -1, 2200); return true
    }
    function deleteScene(name) { const s = Object.assign({}, scenes); delete s[name]; scenes = s; saveScenes() }
    function runScene(name) {
        const acts = scenes[(name || "").trim().toLowerCase()]
        if (!acts) return false
        execute("Scene: " + name, acts); return true
    }
    FileView {
        id: sceneFile
        path: Quickshell.env("HOME") + "/.local/state/glory-scenes.json"
        onLoaded: { try { root.scenes = JSON.parse(text()) } catch (e) {} }
    }

    // plan: [{do: ...}]. Runs the allowed ones through Confirm; returns how many were refused.
    function execute(say, plan) {
        const ok = [], refused = []
        for (const a of Array.isArray(plan) ? plan.slice(0, 8) : []) { const p = prepare(a); if (p) ok.push(p); else refused.push(a?.do ?? "?") }
        lastPlan = { say: say, actions: (Array.isArray(plan) ? plan.slice(0, 8) : []).filter((a, i) => i < 8 && prepare(a)) }
        if (!ok.length) { Island.splash("\uf075", say || "Nothing to change", refused.length ? "not allowed: " + refused.join(", ") : "", "dim", -1, 4500); return refused.length }
        const opens = ok.filter(p => p.keepOpen), changes = ok.filter(p => !p.keepOpen)
        if (!changes.length) { for (const p of opens) p.run(); return refused.length }
        Confirm.keep(say || "Keep these changes?", ok.map(p => p.label), () => { for (const p of ok) p.run() },
                     () => { for (const p of changes) p.undo?.() }, 10)
        return refused.length
    }

    // ---- which agent answers "/": backend + model. Switch from Spotlight ("/ use") or Settings > Pill ----
    readonly property var choices: [
        { id: "claude:sonnet", backend: "claude", model: "sonnet", name: "Claude Sonnet", sub: "Fast, the default" },
        { id: "claude:opus", backend: "claude", model: "opus", name: "Claude Opus", sub: "Slower, better at vague requests" },
        { id: "claude:haiku", backend: "claude", model: "haiku", name: "Claude Haiku", sub: "Quickest, simple requests" },
        { id: "agy:gemini-4-carbon-low", backend: "agy", model: "gemini-4-carbon-low", name: "Gemini 4 Carbon (low)", sub: "Antigravity, about 7-10 s" },
        { id: "agy:gemini-4-carbon-medium", backend: "agy", model: "gemini-4-carbon-medium", name: "Gemini 4 Carbon (medium)", sub: "Antigravity, thinks longer" },
        { id: "agy:gemini-4-neon-low", backend: "agy", model: "gemini-4-neon-low", name: "Gemini 4 Neon (low)", sub: "Antigravity" },
        { id: "agy:gemini-4-hydrogen-low", backend: "agy", model: "gemini-4-hydrogen-low", name: "Gemini 4 Hydrogen (low)", sub: "Antigravity" }
    ]
    readonly property string activeId: Config.s.agentBackend === "agy" ? "agy:" + (Config.s.agyModel || "gemini-4-carbon-low") : "claude:" + (Config.s.agentModel || "sonnet")
    readonly property string activeName: (choices.find(c => c.id === activeId) ?? { name: activeId }).name
    function use(id) {
        const c = choices.find(x => x.id === id || x.model === id); if (!c) return false
        Config.s.agentBackend = c.backend
        if (c.backend === "agy") Config.s.agyModel = c.model; else Config.s.agentModel = c.model
        Island.splash("\uf2db", "Desktop agent", c.name, "ok", -1, 2200)
        return true
    }

    // ---- background tasks: Claude with web tools only, no desktop access. The answer lands in the Shelf as a markdown file.
    // They queue (one runs at a time) and can be cancelled; routines (services/Routines.qml) feed the same queue ----
    property var bgQueue: []                      // [{ task, rid }]
    property string bgTask: ""
    property string bgRid: ""
    property bool bgCancelled: false
    signal bgDone(string rid, bool ok, string path)
    readonly property bool bgBusy: bgProc.running || writer.running
    readonly property string bgDir: Quickshell.env("HOME") + "/Documents/GLORY Tasks"
    function bg(task, rid) {
        task = (task || "").trim()
        if (!task) return false
        bgQueue = bgQueue.concat([{ task: task, rid: rid || "" }])
        if (bgBusy || bgQueue.length > 1) Island.splash("\uf0d0", "Queued", task.slice(0, 50), "dim", -1, 1800)
        return true
    }
    function bgCancel() {
        if (!bgProc.running) return false
        bgCancelled = true; bgProc.signal(15); return true
    }
    function bgUnqueue(i) { const q = bgQueue.slice(); q.splice(i, 1); bgQueue = q }
    function startNext() {
        if (bgBusy || !bgQueue.length) return
        const it = bgQueue[0]; bgQueue = bgQueue.slice(1)
        bgTask = it.task; bgRid = it.rid; bgCancelled = false
        Agents.set("bg-task", "background", "working", it.task)
        bgProc.command = ["claude", "-p", "--output-format", "json", "--strict-mcp-config", "--tools", "WebSearch,WebFetch", "--allowedTools", "WebSearch WebFetch",
                          "--append-system-prompt", "You are doing a background research task for Donnie. Finish it in one go and answer in tidy markdown with sources where you used the web. No questions back.", "--", it.task]
        bgProc.running = true
        Island.splash("\uf0d0", "Working in the background", it.task.slice(0, 50), "dim", -1, 2200)
    }
    Timer { interval: 500; repeat: true; running: root.bgQueue.length > 0 && !root.bgBusy; onTriggered: root.startNext() }
    function bgEnd(ok, path, why) {
        if (!ok) { Agents.set("bg-task", "background", "gone", ""); Island.splash(bgCancelled ? "\uf05e" : "\uf071", bgCancelled ? "Cancelled" : "Background task failed", why || bgTask.slice(0, 50), "dim", -1, 3500) }
        else Agents.set("bg-task", "background", "done", bgTask)       // also raises the "finished" notice
        bgDone(bgRid, ok, path)
        if (bgQueue.length) Agents.set("bg-task", "background", "working", bgQueue[0].task)
    }
    Process {
        id: bgProc
        workingDirectory: Quickshell.env("HOME")
        environment: ({ "GLORY_ASK": "1" })
        stdout: StdioCollector {
            onStreamFinished: {
                let res = ""
                try { res = String(JSON.parse(text).result ?? "") } catch (e) {}
                if (!res.trim()) { root.bgEnd(false, "", root.bgCancelled ? "" : "claude returned nothing"); return }
                const slug = root.bgTask.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 40) || "task"
                const path = root.bgDir + "/" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmm") + "-" + slug + ".md"
                writer.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s\n" "$2" > "$3"', "sh", root.bgDir, "# " + root.bgTask + "\n\n" + res, path]
                writer.path = path
                writer.running = true
            }
        }
    }
    Process {
        id: writer
        property string path: ""
        onExited: code => {
            if (code !== 0) { root.bgEnd(false, "", "couldn't save the answer"); return }
            Shelf.add([path])
            root.bgEnd(true, path, "")
        }
    }

    // ---- clipboard actions: only when you pick one; the text goes to the Ask chat ----
    readonly property var clipActs: ({
        summarize: "Summarize this in a few short bullet points:",
        explain:   "Explain what this is and what I should do about it (if it's an error or code, say what's wrong):",
        translate: "Translate this into English (say what the language was):",
        shorten:   "Rewrite this shorter and clearer, keep my voice. Give only the rewrite:" })
    property string clipKind: ""
    function clip(kind) {
        if (!clipActs[kind] || clipProc.running) return false
        clipKind = kind; clipProc.running = true; return true
    }
    Process {
        id: clipProc
        command: ["wl-paste", "-n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (!t) { Island.splash("\uf0ea", "Clipboard is empty", "", "dim", -1, 2200); return }
                Ask.reset()
                Ask.ask(root.clipActs[root.clipKind] + "\n\n" + t.slice(0, 6000))
                Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen; Desk.pillState = "ask"
            }
        }
    }

    // ---- asking Claude ----
    function state() {
        const s = {}; for (const k of Object.keys(settingKeys)) s[k] = Config.s[k]
        return { eq: { running: Eq.running, preset: Eq.current, bypassed: Eq.bypassed, presets: Eq.presets.filter(p => p !== Eq.liveName) },
                 nightlight: NightLight.forced, night_k: Config.s.nightK, caffeine: Caffeine.on,
                 volume_percent: Math.round(Audio.volume * 100), muted: Audio.sink?.audio?.muted ?? false, settings: s }
    }
    readonly property string catalog:
        "Allowed actions (JSON objects, field \"do\"):\n" +
        "{\"do\":\"eq_load\",\"preset\":<one of eq.presets>}  {\"do\":\"eq_bypass\",\"on\":bool}\n" +
        "{\"do\":\"nightlight\",\"on\":bool}  {\"do\":\"night_temp\",\"k\":1500-6500 (lower = warmer)}\n" +
        "{\"do\":\"caffeine\",\"on\":bool}  {\"do\":\"volume\",\"percent\":0-150}  {\"do\":\"mute\",\"on\":bool}\n" +
        "{\"do\":\"setting\",\"key\":<osd|wavy|showWeather|eqAuto|dlIsland|shotIsland|notifIsland|nightAuto|rotateMin(0-1440)|osdMs(600-6000)>,\"value\":bool|int}\n" +
        "{\"do\":\"open\",\"panel\":<spotlight|settings|calendar|tuner|notes|shelf|screentime|clips|net|control>}"
    function ask(q) {
        q = (q || "").trim()
        if (!q || busy) return
        busy = true
        Island.splash("\uf0d0", "Thinking…", q.length > 50 ? q.slice(0, 50) + "…" : q, "dim", -1, 6000)
        const sys = "You are the control layer of Donnie's desktop shell. You have no tools. Reply with ONE JSON object and nothing else: " +
            "{\"say\":\"<one short sentence describing what you are doing>\",\"actions\":[...]}. Use only actions from the catalog; " +
            "if the request needs something outside it, return an empty actions list and explain briefly in say. " +
            "Choose values sensibly (warm = night light about 3500 K). Never invent preset names.\n" + catalog +
            "\nCurrent state: " + JSON.stringify(state())
        if (Config.s.agentBackend === "agy") {
            // Antigravity has its own tools, so the safety is the same as for Claude: no skip-permissions flag (anything needing a
            // permission is refused in print mode), a JSON schema for the answer, and GLORY only ever runs catalog actions.
            const schema = JSON.stringify({ type: "object", required: ["say", "actions"], properties: { say: { type: "string" },
                actions: { type: "array", items: { type: "object", required: ["do"], additionalProperties: true, properties: { do: { type: "string" } } } } } })
            proc.command = ["agy", "-p", sys + "\n\nRequest: " + q, "--output-format", "json", "--json-schema", schema,
                            "--model", Config.s.agyModel || "gemini-4-carbon-low", "--print-timeout", "90s"]
        } else
        proc.command = ["claude", "-p", "--output-format", "json", "--strict-mcp-config", "--tools", "", "--model", Config.s.agentModel || "sonnet",
                        "--append-system-prompt", sys, "--", q]
        proc.running = true
    }
    Process {
        id: proc
        workingDirectory: Quickshell.env("HOME")
        environment: ({ "GLORY_ASK": "1" })
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false
                console.info("agent: reply", Config.s.agentBackend, text.slice(0, 600).replace(/\n/g, " "))
                let res = "", plan = null
                try {
                    const j = JSON.parse(text)
                    res = String(j.result ?? j.response ?? "")
                    if (j.structured_output) plan = j.structured_output                     // agy: only a fallback, it can drop fields
                } catch (e) { Island.splash("\uf071", "No answer", Config.s.agentBackend + " returned nothing readable", "dim", -1, 4000); return }
                {
                    const m = res.match(/\{[\s\S]*?\}(?=\s*$|\s*\n\s*\{)/)
                    let p2 = null
                    try { p2 = m ? JSON.parse(m[0]) : null } catch (e) {}
                    if (!p2) { const m2 = res.match(/\{[\s\S]*\}/); try { p2 = m2 ? JSON.parse(m2[0]) : null } catch (e) {} }
                    if (p2 && Array.isArray(p2.actions)) plan = p2
                }
                if (!plan) { Island.splash("\uf075", res.slice(0, 80) || "No plan", "", "dim", -1, 5000); return }
                root.said = String(plan.say ?? "")
                root.execute(root.said, plan.actions)
            }
        }
        onExited: code => { if (code !== 0) root.busy = false }
    }

    IpcHandler {
        target: "agent"
        function ask(q: string): void { root.ask(q) }
        function use(id: string): bool { return root.use(id) }
        function which(): string { return root.activeId }
        // test hook: run a plan without asking Claude, e.g. agent plan '{"say":"x","actions":[{"do":"volume","percent":50}]}'
        function plan(json: string): string {
            let p; try { p = JSON.parse(json) } catch (e) { return "bad json" }
            return "refused " + root.execute(String(p.say ?? ""), p.actions)
        }
        function state(): string { return JSON.stringify(root.state()) }
        function bg(task: string): void { root.bg(task, "") }
        function cancel(): bool { return root.bgCancel() }
        function tasks(): string { return JSON.stringify({ running: root.bgBusy ? root.bgTask : "", queue: root.bgQueue.map(q => q.task) }) }
        function clip(kind: string): bool { return root.clip(kind) }
        function save(name: string): bool { return root.saveScene(name) }
        function scene(name: string): bool { return root.runScene(name) }
        function forget(name: string): void { root.deleteScene(name) }
        function scenes(): string { return JSON.stringify(Object.keys(root.scenes)) }
        function catalogText(): string { return root.catalog }
    }
}
