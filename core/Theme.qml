pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Design tokens. Colours come from GLORY's own palette file ~/.config/glory/palette.json (a copy of the built-in
// Noctalia dark scheme is seeded on first run, core/palette.default.json), so GLORY needs nothing from Noctalia to
// look the same. Settings → Look → Colours = Wallpaper uses the scene-derived set instead.
Singleton {
    id: root

    // -- Noctalia palette ----------------------------------------------------
    property var n: ({})
    readonly property bool fromNoctalia: Config.s.colorSource !== "wallpaper" && n.primary !== undefined
    FileView {
        id: own
        path: Quickshell.env("HOME") + "/.config/glory/palette.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.n = JSON.parse(text()) } catch (e) {} }
        onLoadFailed: { dflt.reload() }                     // first run: use the shipped scheme and save it as the user's copy
        printErrors: false
    }
    FileView {
        id: dflt
        path: Qt.resolvedUrl("palette.default.json")
        printErrors: false
        onLoaded: { try { root.n = JSON.parse(text()); own.setText(text()) } catch (e) {} }
    }
    function nc(key, fallback) { return fromNoctalia && n[key] ? n[key] : fallback }
    function alpha(c, a) { const k = Qt.color(c); return Qt.rgba(k.r, k.g, k.b, a) }

    // -- palette ------------------------------------------------------------
    function tint(base, toward, amt) { return Scene.mix(base, toward, amt) }
    function lift(c, l) { const k = Qt.color(c); return Qt.hsla(k.hslHue < 0 ? 0 : k.hslHue, Math.min(1, k.hslSaturation * 0.9 + 0.1), l, 1) }

    readonly property color base:    nc("surface", tint("#07090f", Scene.colA, 0.45))
    readonly property color raised:  nc("surfaceContainer", tint("#0d111b", Scene.colB, 0.12))
    readonly property color card:    nc("surfaceContainerHigh", tint("#141a28", Scene.colB, 0.18))
    readonly property color glass:   Qt.rgba(raised.r, raised.g, raised.b, 0.86)
    readonly property color glassHi: Qt.rgba(card.r, card.g, card.b, 0.92)
    // the edge-attached frame (bar tab, drop-down panels): near-opaque, flat
    readonly property color frame:   Qt.rgba(base.r, base.g, base.b, 0.94)
    // pill groups inside the frame
    readonly property color pill:    Qt.rgba(1, 1, 1, 0.055)
    readonly property color pillHi:  Qt.rgba(1, 1, 1, 0.10)
    // ChillPill-style pill: near-black, neutral greys, accent only for state
    // -- skins (Settings → Look → Skin): chill · prism · holo · frost · vapor · crt · obsidian · liquid · glass · neon · block --
    readonly property string skin: Config.s.skin || "chill"
    readonly property color pitchBase: fromNoctalia ? n.surface : Qt.rgba(0.043, 0.043, 0.051, 1)
    readonly property color pitch: skin === "liquid"   ? alpha(pitchBase, 0.30)
                                 : skin === "glass"    ? alpha(pitchBase, 0.42)
                                 : skin === "frost"    ? alpha(pitchBase, 0.50)
                                 : skin === "vapor"    ? alpha(pitchBase, 0.68)
                                 : skin === "neon"     ? alpha(pitchBase, 0.72)
                                 : skin === "holo"     ? alpha(pitchBase, 0.78)
                                 : skin === "prism"    ? alpha(pitchBase, 0.88)
                                 : skin === "crt"      ? alpha(pitchBase, 0.90)
                                 : skin === "obsidian" ? Qt.rgba(0.025, 0.025, 0.032, 0.98)
                                 : skin === "block"    ? (fromNoctalia ? alpha(n.surfaceContainer, 0.98) : Qt.rgba(0.07, 0.07, 0.09, 0.98))
                                 : alpha(pitchBase, 0.96)
    // while a panel is open the glass skins firm up, so text stays readable over bright windows
    readonly property color pitchOpen: skin === "liquid" || skin === "glass" || skin === "frost" || skin === "vapor" || skin === "prism" || skin === "holo" ? alpha(pitchBase, 0.95) : pitch
    readonly property color pitchCard: skin === "glass" || skin === "liquid" ? Qt.rgba(1, 1, 1, 0.09)
                                     : skin === "frost"    ? Qt.rgba(0.85, 0.94, 1.0, 0.10)
                                     : skin === "vapor"    ? alpha(secondary, 0.09)
                                     : skin === "holo" || skin === "crt" ? alpha(primary, 0.07)
                                     : skin === "obsidian" ? Qt.rgba(1, 1, 1, 0.035)
                                     : skin === "prism"    ? Qt.rgba(1, 1, 1, 0.055)
                                     : fromNoctalia ? alpha(n.surfaceContainerHighest, 0.55) : Qt.rgba(1, 1, 1, 0.065)
    readonly property color pillEdge: skin === "liquid"   ? Qt.rgba(1, 1, 1, 0.06)
                                    : skin === "glass"    ? Qt.rgba(1, 1, 1, 0.22)
                                    : skin === "frost"    ? Qt.rgba(0.82, 0.93, 1.0, 0.34)
                                    : skin === "vapor"    ? alpha(secondary, 0.75)
                                    : skin === "neon"     ? alpha(primary, 0.95)
                                    : skin === "crt"      ? alpha(primary, 0.72)
                                    : skin === "holo"     ? alpha(primary, 0.58)
                                    : skin === "prism"    ? alpha(primary, 0.35)
                                    : skin === "obsidian" ? Qt.rgba(1, 1, 1, 0.11)
                                    : skin === "block"    ? "transparent"
                                    : Qt.rgba(1, 1, 1, 0.07)
    readonly property real pillEdgeW: skin === "neon" ? px(1.6) : skin === "crt" || skin === "vapor" ? px(1.4) : skin === "holo" ? px(1.2) : skin === "block" ? 0 : 1
    readonly property real panelRadius: skin === "crt" ? px(3) : skin === "holo" ? px(6) : skin === "block" ? px(10) : skin === "obsidian" ? px(12) : skin === "prism" ? px(16) : skin === "vapor" ? px(24) : px(22)
    function pillRound(h) { return skin === "crt" ? px(4) : skin === "holo" ? px(7) : skin === "block" ? px(9) : skin === "obsidian" ? px(11) : h / 2 }
    readonly property color pillText:  nc("onSurface", "#e8e8ea")
    readonly property color pillDim:   nc("onSurfaceVariant", "#8d8d94")

    readonly property color primary:   nc("primary", lift(Scene.colD, 0.78))
    readonly property color secondary: nc("secondary", lift(Scene.colB, 0.72))
    readonly property color tertiary:  nc("tertiary", lift(Scene.colC, 0.76))
    readonly property color inkOnPrimary: nc("onPrimary", "#07090f")

    readonly property color text:      nc("onSurface", "#e9eefc")
    readonly property color textDim:   fromNoctalia ? alpha(n.onSurfaceVariant, 0.9) : Qt.rgba(0.80, 0.85, 0.95, 0.62)
    readonly property color textFaint: fromNoctalia ? alpha(n.onSurfaceVariant, 0.55) : Qt.rgba(0.80, 0.85, 0.95, 0.34)
    readonly property color hairline:  Qt.rgba(1, 1, 1, 0.09)
    readonly property color highlight: Qt.rgba(1, 1, 1, 0.14)

    readonly property color ok:    tint("#6fe3a5", primary, 0.1)
    readonly property color warn:  tint("#ffc857", primary, 0.1)
    readonly property color error: nc("error", tint("#ff6b6b", primary, 0.1))

    // -- type ---------------------------------------------------------------
    // Mono everywhere, small and calm (shiori / quickshell-dots look).
    readonly property string fontDisplay: "AtkynsonMono Nerd Font Propo"
    readonly property string fontText: "AtkynsonMono Nerd Font Propo"
    readonly property string fontMono: "AtkynsonMono Nerd Font"

    // -- shape --------------------------------------------------------------
    readonly property int rCard: 18
    readonly property int rControl: 12
    readonly property int rPill: 999
    readonly property int chamfer: 14

    // -- UI scale -----------------------------------------------------------
    // All three outputs are 4K at scale 1.0, so everything is authored in 4K pixels.
    property real ui: Config.s.uiScale > 0.5 ? Config.s.uiScale : 1.6
    function px(n) { return Math.round(n * ui) }
}
