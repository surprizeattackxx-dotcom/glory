pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Every on/off switch in one list (idea: Omarchy's Trigger > Toggle). Spotlight "~" (SUPER+CTRL+O) lists them; Enter flips the one you pick.
Singleton {
    id: root
    property bool perf: false                    // performance mode: Hyprland animations, blur and shadows off (until the next config reload)
    property var perfSaved: ({})
    readonly property var perfKeys: ["animations:enabled", "decoration:blur:enabled", "decoration:shadow:enabled"]

    readonly property var list: [
        { key: "night",  name: "Night light",       sub: "Warm the screens",                                    on: NightLight.active },
        { key: "dnd",    name: "Do not disturb",    sub: "Silence notification popups",                         on: Desk.dnd },
        { key: "awake",  name: "Stay awake",        sub: "No screensaver or idle lock (caffeine)",              on: Caffeine.on },
        { key: "perf",   name: "Performance mode",  sub: "Animations, blur and shadows off until you reload",   on: perf },
        { key: "saver",  name: "Screensaver",       sub: "Starts after " + Math.max(1, Config.s.screensaverMin || 10) + " idle min",  on: Config.s.screensaverMin > 0 },
        { key: "idle",   name: "Lock when idle",    sub: "Locks after " + Math.max(1, Config.s.lockIdleMin || 10) + " idle min",    on: Config.s.lockIdleMin > 0 },
        { key: "crash",  name: "Crash alerts",      sub: "A notice when an app crashes, click to diagnose",     on: Config.s.crashWatch },
        { key: "agents", name: "Coding-agent chip", sub: "Claude Code status beside the clock",                 on: Config.s.agentIsland }
    ]
    function flip(key) {
        switch (key) {
        case "night": NightLight.forced = !NightLight.forced; break
        case "dnd": Desk.setDnd(!Desk.dnd); break
        case "awake": Caffeine.on = !Caffeine.on; break
        case "perf": setPerf(!perf); break
        case "saver": Config.s.screensaverMin = Config.s.screensaverMin > 0 ? 0 : 10; break
        case "idle": Config.s.lockIdleMin = Config.s.lockIdleMin > 0 ? 0 : 10; break
        case "crash": Config.s.crashWatch = !Config.s.crashWatch; break
        case "agents": Config.s.agentIsland = !Config.s.agentIsland; break
        default: return false
        }
        const t = list.find(x => x.key === key)
        Island.splash("\uf205", t.name, "", "ok", -1, 1500)
        return true
    }

    // ---- performance mode ----
    function setPerf(on) {
        if (on === perf) return
        if (on) { readProc.running = true; return }               // read what is set now, then switch off
        applyPerf(perfSaved)
        perf = false
    }
    // Hyprland 0.56 with a Lua config: `hyprctl keyword` is refused, `hyprctl eval` runs Lua. Values: saved ones (restore) or all off.
    function applyPerf(v) {
        const on = k => (v === null ? "false" : (v[k] === 0 ? "false" : "true"))      // null = switch everything off; otherwise restore (anything unreadable counts as on)
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ animations = { enabled = " + on("animations:enabled") + " }, decoration = { blur = { enabled = " +
                                 on("decoration:blur:enabled") + " }, shadow = { enabled = " + on("decoration:shadow:enabled") + " } } })"])
    }
    Process {
        id: readProc
        command: ["sh", "-c", "for k in " + root.perfKeys.join(" ") + "; do printf '%s=%s\\n' \"$k\" \"$(hyprctl getoption $k -j | sed -n 's/.*\"\\(int\\|bool\\)\": *\\([a-z0-9]*\\).*/\\2/p' | head -1)\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = {}
                for (const l of text.trim().split("\n")) { const [k, v] = l.split("="); s[k] = v === "true" ? 1 : v === "false" ? 0 : parseInt(v) }
                root.perfSaved = s
                root.applyPerf(null)
                root.perf = true
            }
        }
    }
    Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "configreloaded") root.perf = false } }

    IpcHandler {
        target: "toggles"
        function list(): string { return JSON.stringify(root.list.map(t => ({ key: t.key, name: t.name, on: t.on }))) }
        function flip(key: string): bool { return root.flip(key) }
    }
}
