pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core

// Hyprland window / workspace motion presets, pushed live with `hyprctl eval`
// (no hyprland.lua edits). "yours" leaves hyprland.lua's own animations alone.
// Border colours are NOT touched: Noctalia owns those.
Singleton {
    id: root
    readonly property string preset: Config.s.winMotion

    // curve definitions + per-leaf animations, as Lua
    readonly property var presets: ({
        glory: `
hl.curve("gloryPop",  { type = "spring", mass = 1, stiffness = 230, dampening = 19 })
hl.curve("gloryOut",  { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })
hl.curve("gloryEase", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.animation({ leaf = "windows",       enabled = true, speed = 5,   spring = "gloryPop" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 5,   spring = "gloryPop",  style = "popin 82%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 2.2, bezier = "gloryOut",  style = "popin 88%" })
hl.animation({ leaf = "windowsMove",   enabled = true, speed = 5,   spring = "gloryPop" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 2.2, bezier = "gloryEase" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 2,   bezier = "gloryOut" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 4,   bezier = "gloryEase", style = "slidefadevert 12%" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 4,   bezier = "gloryEase", style = "slidefadevert 12%" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4,   bezier = "gloryEase", style = "slidefadevert 12%" })`,
        snappy: `
hl.curve("glorySnap", { type = "spring", mass = 1, stiffness = 320, dampening = 30 })
hl.curve("gloryQuick", { type = "bezier", points = { { 0.2, 0.9 }, { 0.1, 1 } } })
hl.animation({ leaf = "windows",       enabled = true, speed = 7,   spring = "glorySnap" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 7,   spring = "glorySnap", style = "popin 92%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 3,   bezier = "gloryQuick", style = "popin 94%" })
hl.animation({ leaf = "windowsMove",   enabled = true, speed = 7,   spring = "glorySnap" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 3,   bezier = "gloryQuick" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 3,   bezier = "gloryQuick" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 5,   bezier = "gloryQuick", style = "slide" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 5,   bezier = "gloryQuick", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 5,   bezier = "gloryQuick", style = "slide" })`,
        calm: `
hl.curve("gloryCalm", { type = "bezier", points = { { 0.22, 1 }, { 0.36, 1 } } })
hl.curve("gloryCalmOut", { type = "bezier", points = { { 0.5, 0 }, { 0.75, 0 } } })
hl.animation({ leaf = "windows",       enabled = true, speed = 4,   bezier = "gloryCalm" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4,   bezier = "gloryCalm", style = "popin 94%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 2.5, bezier = "gloryCalmOut", style = "popin 96%" })
hl.animation({ leaf = "windowsMove",   enabled = true, speed = 4,   bezier = "gloryCalm" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 3.5, bezier = "gloryCalm" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 2.5, bezier = "gloryCalmOut" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 5,   bezier = "gloryCalm", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 5,   bezier = "gloryCalm", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 5,   bezier = "gloryCalm", style = "fade" })`,
        bouncy: `
hl.curve("gloryBounce", { type = "spring", mass = 1, stiffness = 190, dampening = 11 })
hl.curve("gloryOut",    { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })
hl.animation({ leaf = "windows",       enabled = true, speed = 5,   spring = "gloryBounce" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 5,   spring = "gloryBounce", style = "popin 70%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 2.4, bezier = "gloryOut",    style = "popin 80%" })
hl.animation({ leaf = "windowsMove",   enabled = true, speed = 5,   spring = "gloryBounce" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 2,   bezier = "default" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 2,   bezier = "gloryOut" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 4,   spring = "gloryBounce", style = "slidevert" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 4,   spring = "gloryBounce", style = "slidevert" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4,   spring = "gloryBounce", style = "slidevert" })`
    })

    property string applied: "yours"
    function apply() {
        const p = preset
        if (p === "yours" || !presets[p]) {
            // only reload when one of ours is live, so hyprland.lua's own values come back
            if (applied !== "yours") Quickshell.execDetached(["hyprctl", "reload"])
            applied = "yours"
            return
        }
        Quickshell.execDetached(["hyprctl", "eval", presets[p]])
        applied = p
    }
    onPresetChanged: apply()
    Component.onCompleted: { Qt.callLater(apply); Qt.callLater(applyBlur) }

    // Glass skins (Aero, Frost, Aurora, Vapor, Ghost, Wire): Hyprland blur behind the pill's translucent glossy glass layer
    readonly property bool glass: Theme.skinDef.blur === true
    onGlassChanged: applyBlur()
    function applyBlur() {
        Quickshell.execDetached(["hyprctl", "eval", `hl.layer_rule({ name = "glory-glass", match = { namespace = "^glory-bar$" }, ignore_alpha = 0.2, blur = ${glass ? "true" : "false"} })`])
    }

    // a Hyprland config reload puts hyprland.lua's animations back; re-apply ours
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "configreloaded") return
            Qt.callLater(root.applyBlur)
            if (root.preset === "yours") { root.applied = "yours"; return }
            reapply.restart()
        }
    }
    Timer { id: reapply; interval: 300; onTriggered: { root.applied = "reloaded"; root.apply() } }
}
