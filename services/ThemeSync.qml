pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Palette writer: pushes GLORY's live palette (from palette.json or the wallpaper scene)
// to GTK3/4, Kitty, Hyprland, and user templates so Noctalia isn't needed for app theming.
Singleton {
    id: root

    property string lastApplied: ""
    property int writes: 0
    property var targets: []
    property var palettes: []

    Process {
        id: listP
        running: true
        command: ["python3", Quickshell.shellPath("scripts/apply-palette.py"), "--list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.targets = JSON.parse(text) } catch (e) { root.targets = [] }
            }
        }
    }
    Process {
        id: palListP
        running: true
        command: ["python3", Quickshell.shellPath("scripts/palettes.py"), "--list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.palettes = JSON.parse(text) } catch (e) { root.palettes = [] }
            }
        }
    }
    Process {
        id: palSetP
        property string targetName: ""
        command: ["python3", Quickshell.shellPath("scripts/palettes.py"), "--apply", palSetP.targetName]
        onExited: code => {
            if (code === 0 && Config.s.ownTheme) root.apply(true)
        }
    }
    Process {
        id: wallPalP
        property string imgPath: ""
        command: [Quickshell.env("HOME") + "/.local/share/glory/venv/bin/python", Quickshell.shellPath("scripts/wallpalette.py"), wallPalP.imgPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text)
                    if (res.name) {
                        Config.s.colorSource = "noctalia"
                        Config.s.paletteName = res.name
                        if (!palListP.running) palListP.running = true
                        if (Config.s.ownTheme) root.apply(true)
                        Island.splash("\uf1fc", "Palette extracted", res.name, "ok", -1, 2400)
                    }
                } catch (e) {}
            }
        }
    }
    function extractFromWallpaper(imagePath) {
        if (!imagePath || wallPalP.running) return
        wallPalP.imgPath = imagePath
        wallPalP.running = true
    }

    function selectPalette(name) {
        if (!name || palSetP.running) return
        Config.s.colorSource = "noctalia"
        Config.s.paletteName = name
        palSetP.targetName = name
        palSetP.running = true
    }
    function refreshTargets() { if (!listP.running) listP.running = true }
    function isEnabled(id) { return Array.from(Config.s.tplDisabled).indexOf(id) < 0 }

    function _hex(c) {
        const k = Qt.color(c)
        const f = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0")
        return "#" + f(k.r) + f(k.g) + f(k.b)
    }

    function snapshot() {
        const n = Theme.n ?? ({})
        const fromFile = Theme.fromNoctalia
        const out = {
            primary: _hex(Theme.primary),
            onPrimary: _hex(Theme.inkOnPrimary),
            primaryContainer: fromFile && n.primaryContainer ? n.primaryContainer : _hex(Theme.tint(Theme.base, Theme.primary, 0.25)),
            secondary: _hex(Theme.secondary),
            onSecondary: fromFile && n.onSecondary ? n.onSecondary : _hex(Theme.base),
            tertiary: _hex(Theme.tertiary),
            error: _hex(Theme.error),
            surface: _hex(Theme.base),
            surfaceContainerLow: fromFile && n.surfaceContainerLow ? n.surfaceContainerLow : _hex(Theme.tint(Theme.base, Theme.text, 0.04)),
            surfaceContainer: _hex(Theme.raised),
            surfaceContainerHigh: _hex(Theme.card),
            surfaceContainerHighest: fromFile && n.surfaceContainerHighest ? n.surfaceContainerHighest : _hex(Theme.tint(Theme.card, Theme.text, 0.06)),
            onSurface: _hex(Theme.text),
            onSurfaceVariant: _hex(Theme.textDim),
            outline: fromFile && n.outline ? n.outline : _hex(Theme.tint(Theme.text, Theme.base, 0.62)),
            outlineVariant: fromFile && n.outlineVariant ? n.outlineVariant : _hex(Theme.tint(Theme.text, Theme.base, 0.78)),
            shadow: fromFile && n.shadow ? n.shadow : "#0b0c1b"
        }
        out["onError"] = fromFile && n.onError ? n.onError : _hex(Theme.base)
        out["disabled"] = Array.from(Config.s.tplDisabled)
        return out
    }

    Process {
        id: writer
        property string payload: "{}"
        command: ["python3", Quickshell.shellPath("scripts/apply-palette.py"), "--reload", "--json", writer.payload]
        onExited: code => {
            if (code === 0) root.writes++
            else console.warn("palette writer exited with code", code)
        }
    }

    Timer {
        id: debounce
        interval: 600
        onTriggered: root.apply(false)
    }

    function schedule() {
        if (Config.s.ownTheme) debounce.restart()
    }

    function apply(force) {
        const payload = JSON.stringify(snapshot())
        if (!force && payload === lastApplied) return
        if (writer.running) return
        lastApplied = payload
        writer.payload = payload
        writer.running = true
    }

    // Re-apply when Theme colours or mode change while ownTheme is enabled
    Connections {
        target: Theme
        function onPrimaryChanged() { root.schedule() }
        function onBaseChanged() { root.schedule() }
        function onSecondaryChanged() { root.schedule() }
        function onTertiaryChanged() { root.schedule() }
    }
    Connections {
        target: Config.s
        function onOwnThemeChanged() { if (Config.s.ownTheme) root.apply(true) }
        function onColorSourceChanged() { root.schedule() }
        function onTplDisabledChanged() { root.schedule() }
    }

    IpcHandler {
        target: "palette"
        function apply(): void { root.apply(true) }
        function set(name: string): void { root.selectPalette(name) }
        function fromWallpaper(path: string): void { root.extractFromWallpaper(path) }
        function list(): string { return root.palettes.map(p => p.name).join("\n") }
        function state(): string { return JSON.stringify({ ownTheme: Config.s.ownTheme, palette: Config.s.paletteName, count: root.palettes.length, writes: root.writes, primary: _hex(Theme.primary), surface: _hex(Theme.base) }) }
    }
}
