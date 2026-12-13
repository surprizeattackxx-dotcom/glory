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
    // -- skins (Settings → Look → Skin) --
    // One table drives every skin. Fields (all optional, chill is the default):
    //   pitch/open  pill fill at rest / while a panel is open     card  inner card tint
    //   edge/edgeW  outline colour and width                      panel panel corner radius (px)
    //   round       pill corner radius in px, -1 = full capsule   text/dim fixed ink for light skins
    //   fx          overlay painted by components/SkinFx.qml      blur  Hyprland blur behind the pill
    readonly property string skin: Config.s.skin || "chill"
    readonly property color pitchBase: fromNoctalia ? n.surface : Qt.rgba(0.043, 0.043, 0.051, 1)
    readonly property var skinDefs: {
        const P = pitchBase, pr = rawPrimary, sc = rawSecondary, te = rawTertiary
        const W = (a) => Qt.rgba(1, 1, 1, a)
        const dflt = {
            pitch: alpha(P, 0.96), open: undefined,
            card: fromNoctalia ? alpha(n.surfaceContainerHighest, 0.55) : W(0.065),
            edge: W(0.07), edgeW: 1, panel: 22, round: -1,
            text: undefined, dim: undefined, fx: "", blur: false
        }
        const d = {
            chill: {},
            liquid: { pitch: alpha(P, 0.32), open: alpha(P, 0.94), card: W(0.09), edge: W(0.12) },
            aero: { pitch: alpha(P, 0.56), open: alpha(P, 0.94), card: W(0.13), edge: W(0.45), edgeW: 1.3, panel: 18, fx: "aero", blur: true },
            holo: { pitch: alpha(P, 0.78), open: alpha(P, 0.94), card: alpha(pr, 0.07), edge: alpha(pr, 0.58), edgeW: 1.2, panel: 6, round: 7 },
            prism: { pitch: alpha(P, 0.88), open: alpha(P, 0.94), card: W(0.055), edge: alpha(pr, 0.42), panel: 16 },
            blueprint: { pitch: Qt.rgba(0.04, 0.10, 0.21, 0.90), open: Qt.rgba(0.04, 0.10, 0.21, 0.96), card: Qt.rgba(0.35, 0.72, 1.0, 0.09), edge: Qt.rgba(0.45, 0.82, 1.0, 0.55), panel: 4, round: 4, fx: "blueprint" },
            brutal: { pitch: alpha(P, 0.99), card: W(0.06), edge: pr, edgeW: 2, panel: 0, round: 0 },
            paper: { pitch: Qt.rgba(0.94, 0.92, 0.88, 0.98), card: Qt.rgba(0.08, 0.08, 0.10, 0.065), edge: Qt.rgba(0.12, 0.12, 0.14, 0.78), edgeW: 1.5, panel: 8, round: 9, text: "#141418", dim: "#55555e" },

            // ---- the out-of-the-box ones ----
            terminal: { pitch: Qt.rgba(0.0, 0.03, 0.01, 0.97), card: alpha(pr, 0.07), edge: alpha(pr, 0.7), panel: 3, round: 3, text: pr, dim: alpha(pr, 0.62), fx: "scan" },
            neon: { pitch: Qt.rgba(0.02, 0.02, 0.04, 0.96), card: alpha(pr, 0.08), edge: pr, edgeW: 2, panel: 20, fx: "neon" },
            frost: { pitch: alpha(Qt.tint(P, alpha(sc, 0.22)), 0.42), open: alpha(P, 0.9), card: W(0.12), edge: W(0.32), panel: 20, fx: "frost", blur: true },
            obsidian: { pitch: Qt.rgba(0.01, 0.01, 0.015, 0.99), card: W(0.04), edge: W(0.06), fx: "obsidian" },
            carbon: { pitch: alpha(P, 0.98), card: W(0.05), edge: W(0.09), panel: 12, round: 11, fx: "carbon" },
            ghost: { pitch: alpha(P, 0.12), open: alpha(P, 0.92), card: W(0.05), edge: Qt.rgba(1, 1, 1, 0), edgeW: 0, panel: 16, blur: true },
            wire: { pitch: alpha(P, 0.08), open: alpha(P, 0.92), card: alpha(pr, 0.06), edge: pr, edgeW: 1.5, panel: 10, blur: true },
            halftone: { pitch: alpha(lift(pr, 0.86), 0.98), card: Qt.rgba(0, 0, 0, 0.07), edge: "#15151a", edgeW: 2.5, panel: 10, round: 12, text: "#15151a", dim: "#4a4a55", fx: "dots" },
            ledger: { pitch: Qt.rgba(0.98, 0.96, 0.88, 0.98), card: Qt.rgba(0.1, 0.15, 0.3, 0.06), edge: Qt.rgba(0.16, 0.23, 0.42, 0.55), panel: 6, round: 6, text: "#1c2230", dim: "#586078", fx: "ruled" },
            bevel: { pitch: Qt.rgba(0.753, 0.753, 0.753, 1), card: Qt.rgba(0, 0, 0, 0.08), edge: "#404040", panel: 0, round: 0, text: "#000000", dim: "#404040", fx: "bevel" },
            hazard: { pitch: alpha(P, 0.98), card: W(0.05), edge: "#f5c400", edgeW: 2, panel: 2, round: 2, fx: "hazard" },
            handheld: { pitch: "#8bac0f", card: Qt.rgba(0.06, 0.22, 0.06, 0.10), edge: "#0f380f", edgeW: 2, panel: 6, round: 6, text: "#0f380f", dim: "#306230", fx: "lcd" },
            deco: { pitch: alpha(P, 0.97), card: Qt.rgba(0.83, 0.69, 0.22, 0.06), edge: "#d4af37", edgeW: 1.2, panel: 2, round: 2, fx: "deco" },
            chalk: { pitch: Qt.rgba(0.12, 0.16, 0.14, 0.97), card: W(0.06), edge: W(0.22), panel: 8, round: 8, text: "#ece9e0", dim: "#a9ada5", fx: "chalk" },
            aurora: { pitch: alpha(P, 0.62), open: alpha(P, 0.92), card: W(0.08), edge: alpha(sc, 0.4), panel: 20, fx: "aurora", blur: true },
            candy: { pitch: alpha(lift(te, 0.84), 0.98), card: Qt.rgba(0.16, 0.10, 0.25, 0.07), edge: "#ffffff", edgeW: 3, panel: 24, text: "#2a2238", dim: "#5d5470", fx: "gloss" },
            pixel: { pitch: alpha(P, 0.99), card: W(0.06), edge: pr, edgeW: 3, panel: 0, round: 0, fx: "pixel" },
            vapor: { pitch: alpha(Qt.tint(P, alpha(sc, 0.25)), 0.7), open: alpha(P, 0.93), card: alpha(te, 0.07), edge: alpha(te, 0.5), panel: 20, fx: "vapor", blur: true }
        }
        const out = {}
        for (const k in d) { out[k] = {}; for (const f in dflt) out[k][f] = d[k][f] !== undefined ? d[k][f] : dflt[f] }
        return out
    }
    readonly property var skinDef: skinDefs[skin] || skinDefs.chill
    readonly property color pitch: skinDef.pitch
    // while a panel is open the glass skins firm up, so text stays readable over bright windows
    readonly property color pitchOpen: skinDef.open !== undefined ? skinDef.open : skinDef.pitch
    readonly property color pitchCard: skinDef.card
    readonly property color pillEdge: skinDef.edge
    readonly property real pillEdgeW: skinDef.edgeW === 1 ? 1 : px(skinDef.edgeW)
    readonly property real panelRadius: px(skinDef.panel)
    // skin-aware "white wash" for hovers, tracks and hairlines: black on the light skins so it stays visible
    function wash(a) { return lightSkin ? Qt.rgba(0, 0, 0, Math.min(1, a * 1.2)) : Qt.rgba(1, 1, 1, a) }
    function pillRound(h) { return skinDef.round < 0 ? h / 2 : px(skinDef.round) }
    readonly property color pillText:  skinDef.text !== undefined ? skinDef.text : nc("onSurface", "#e8e8ea")
    readonly property color pillDim:   skinDef.dim !== undefined ? skinDef.dim : nc("onSurfaceVariant", "#8d8d94")

    // light skins (pale pill): accents are deepened so glyphs and fills stay visible on them
    readonly property bool lightSkin: ["paper", "halftone", "ledger", "bevel", "handheld", "candy"].includes(skin)
    function deepen(c, cap) { const k = Qt.color(c); return Qt.hsla(k.hslHue < 0 ? 0 : k.hslHue, Math.min(1, k.hslSaturation * 0.9 + 0.1), Math.min(k.hslLightness, cap), 1) }
    function onSkin(c) { return lightSkin ? deepen(c, skin === "handheld" ? 0.2 : 0.36) : c }
    readonly property color rawPrimary:   nc("primary", lift(Scene.colD, 0.78))
    readonly property color rawSecondary: nc("secondary", lift(Scene.colB, 0.72))
    readonly property color rawTertiary:  nc("tertiary", lift(Scene.colC, 0.76))
    readonly property color primary:   onSkin(rawPrimary)
    readonly property color secondary: onSkin(rawSecondary)
    readonly property color tertiary:  onSkin(rawTertiary)
    readonly property color inkOnPrimary: lightSkin ? "#fbfbfd" : nc("onPrimary", "#07090f")

    readonly property color text:      nc("onSurface", "#e9eefc")
    readonly property color textDim:   fromNoctalia ? alpha(n.onSurfaceVariant, 0.9) : Qt.rgba(0.80, 0.85, 0.95, 0.62)
    readonly property color textFaint: fromNoctalia ? alpha(n.onSurfaceVariant, 0.55) : Qt.rgba(0.80, 0.85, 0.95, 0.34)
    readonly property color hairline:  Qt.rgba(1, 1, 1, 0.09)
    readonly property color highlight: Qt.rgba(1, 1, 1, 0.14)

    readonly property color ok:    onSkin(tint("#6fe3a5", primary, 0.1))
    readonly property color warn:  onSkin(tint("#ffc857", primary, 0.1))
    readonly property color error: onSkin(nc("error", tint("#ff6b6b", primary, 0.1)))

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

    // -- macOS Tahoe look (dock, Tahoe control center) -----------------------
    // Sizes are authored in macOS points; 1 pt = 1.25 GLORY px, so 4K at ui 1.6 lands on Retina 2x.
    readonly property real tu: ui * 1.25
    function t(n) { return Math.round(n * tu) }
    readonly property string fontTahoe: "Inter"
    readonly property bool dockMode: Config.s.bottomStyle === "dock"
    readonly property int dockTile: t(Config.s.dockIcon)              // one icon slot
    readonly property int dockH: Math.round(dockTile * 1.2)           // glass height (ref: 58 pt at tile 48)
    readonly property int dockGap: t(5)                               // glass to the screen's bottom edge
}
