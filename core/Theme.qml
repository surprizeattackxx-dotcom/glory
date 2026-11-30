pragma Singleton
import QtQuick
import Quickshell

// Design tokens. Surfaces are tinted space-blue; the accent triad is pulled from the live scene.
Singleton {
    id: root

    // -- palette ------------------------------------------------------------
    function tint(base, toward, amt) { return Scene.mix(base, toward, amt) }
    function lift(c, l) { const k = Qt.color(c); return Qt.hsla(k.hslHue < 0 ? 0 : k.hslHue, Math.min(1, k.hslSaturation * 0.9 + 0.1), l, 1) }

    readonly property color base:    tint("#07090f", Scene.colA, 0.45)
    readonly property color raised:  tint("#0d111b", Scene.colB, 0.12)
    readonly property color card:    tint("#141a28", Scene.colB, 0.18)
    readonly property color glass:   Qt.rgba(raised.r, raised.g, raised.b, 0.62)
    readonly property color glassHi: Qt.rgba(card.r, card.g, card.b, 0.78)

    readonly property color primary:   lift(Scene.colD, 0.78)
    readonly property color secondary: lift(Scene.colB, 0.72)
    readonly property color tertiary:  lift(Scene.colC, 0.76)
    readonly property color inkOnPrimary: "#07090f"

    readonly property color text:      "#e9eefc"
    readonly property color textDim:   Qt.rgba(0.80, 0.85, 0.95, 0.62)
    readonly property color textFaint: Qt.rgba(0.80, 0.85, 0.95, 0.34)
    readonly property color hairline:  Qt.rgba(1, 1, 1, 0.09)
    readonly property color highlight: Qt.rgba(1, 1, 1, 0.14)

    readonly property color ok:    tint("#6fe3a5", primary, 0.1)
    readonly property color warn:  tint("#ffc857", primary, 0.1)
    readonly property color error: tint("#ff6b6b", primary, 0.1)

    // -- type ---------------------------------------------------------------
    readonly property string fontDisplay: "Inter Display"
    readonly property string fontText: "Inter"
    readonly property string fontMono: "AtkynsonMono Nerd Font"

    // -- shape --------------------------------------------------------------
    readonly property int rCard: 28
    readonly property int rControl: 20
    readonly property int rPill: 999
    readonly property int chamfer: 14

    // -- UI scale -----------------------------------------------------------
    // All three outputs are 4K at scale 1.0, so everything is authored in 4K pixels.
    property real ui: 1.6
    function px(n) { return Math.round(n * ui) }
}
