import QtQuick
import qs.core
import qs.services

// Signature surface overlays for specialty skins (Theme.skinDef.fx): Aero gloss, Blueprint CAD grid,
// Carbon weave, plus the painted ones in fxCanvas below (scanlines, neon rim, halftone, ruled paper,
// win95 bevel, hazard stripe, LCD grid, deco border, chalk, aurora, gloss, pixel dither, vapor grid).
// Zero cost when a skin has no fx.
Item {
    id: root
    property real radius: 0
    anchors.fill: parent
    visible: Theme.skinDef.fx !== "" && !Desk.gameMode

    // ---- Frutiger Aero: 50/50 top-half specular gloss + inner white shine ----
    Rectangle {
        visible: Theme.skin === "aero"
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: parent.height * 0.5
        radius: Math.max(0, root.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.34) }
            GradientStop { position: 0.92; color: Qt.rgba(1, 1, 1, 0.08) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
    Rectangle {
        visible: Theme.skin === "aero"
        anchors.fill: parent; anchors.margins: 1.5
        radius: Math.max(0, root.radius - 1.5)
        color: "transparent"
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.24)
    }

    // ---- Blueprint: subtle CAD micro-grid + corner crosshairs ----
    Canvas {
        id: bpCanvas
        visible: Theme.skin === "blueprint"
        anchors.fill: parent
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const step = Math.max(12, Math.round(Theme.px(16)))
            ctx.strokeStyle = "rgba(115, 205, 255, 0.08)"
            ctx.lineWidth = 1
            ctx.beginPath()
            for (let x = step; x < width; x += step) { ctx.moveTo(x + 0.5, 0); ctx.lineTo(x + 0.5, height) }
            for (let y = step; y < height; y += step) { ctx.moveTo(0, y + 0.5); ctx.lineTo(width, y + 0.5) }
            ctx.stroke()

            // Corner '+' crosshairs
            ctx.strokeStyle = "rgba(130, 220, 255, 0.45)"
            const pad = Math.round(Theme.px(8)), arm = Math.round(Theme.px(4))
            const pts = [[pad, pad], [width - pad, pad], [pad, height - pad], [width - pad, height - pad]]
            ctx.beginPath()
            for (const p of pts) {
                ctx.moveTo(p[0] - arm, p[1] + 0.5); ctx.lineTo(p[0] + arm, p[1] + 0.5)
                ctx.moveTo(p[0] + 0.5, p[1] - arm); ctx.lineTo(p[0] + 0.5, p[1] + arm)
            }
            ctx.stroke()
        }
    }

    // ---- Carbon: stealth diagonal micro-weave ----
    Canvas {
        id: cbCanvas
        visible: Theme.skin === "carbon"
        anchors.fill: parent
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const step = Math.max(6, Math.round(Theme.px(7)))
            ctx.strokeStyle = "rgba(255, 255, 255, 0.045)"
            ctx.lineWidth = 1
            ctx.beginPath()
            for (let x = -height; x < width; x += step) {
                ctx.moveTo(x, 0)
                ctx.lineTo(x + height, height)
            }
            ctx.stroke()
            ctx.strokeStyle = "rgba(0, 0, 0, 0.28)"
            ctx.beginPath()
            for (let x = 0; x < width + height; x += step) {
                ctx.moveTo(x, 0)
                ctx.lineTo(x - height, height)
            }
            ctx.stroke()
        }
    }

    // ---- everything else: one canvas, switched on Theme.skinDef.fx ----
    Canvas {
        id: fxCanvas
        readonly property string fx: Theme.skinDef.fx
        visible: ["scan", "neon", "frost", "obsidian", "dots", "ruled", "bevel", "hazard", "lcd", "deco", "chalk", "aurora", "gloss", "pixel", "vapor"].includes(fx)
        anchors.fill: parent
        onFxChanged: if (visible) requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        Connections {
            target: Theme
            function onPrimaryChanged() { if (fxCanvas.visible) fxCanvas.requestPaint() }
            function onSecondaryChanged() { if (fxCanvas.visible) fxCanvas.requestPaint() }
            function onTertiaryChanged() { if (fxCanvas.visible) fxCanvas.requestPaint() }
        }
        function css(c, a) {
            const k = Qt.color(c)
            return "rgba(" + Math.round(k.r * 255) + "," + Math.round(k.g * 255) + "," + Math.round(k.b * 255) + "," + (a === undefined ? k.a : a) + ")"
        }
        function rr(ctx, x, y, w, h, r) {
            r = Math.max(0, Math.min(r, w / 2, h / 2))
            ctx.beginPath()
            ctx.moveTo(x + r, y)
            ctx.arcTo(x + w, y, x + w, y + h, r)
            ctx.arcTo(x + w, y + h, x, y + h, r)
            ctx.arcTo(x, y + h, x, y, r)
            ctx.arcTo(x, y, x + w, y, r)
            ctx.closePath()
        }
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const w = width, h = height, R = root.radius, f = fx
            const pr = Theme.primary, sc = Theme.secondary, te = Theme.tertiary
            if (w < 4 || h < 4) return

            if (f === "scan") {                       // CRT scanlines in the phosphor colour
                const step = Math.max(3, Math.round(Theme.px(3)))
                ctx.fillStyle = css(pr, 0.08)
                for (let y = 0; y < h; y += step) ctx.fillRect(0, y, w, 1)
                const g = ctx.createRadialGradient(w / 2, h / 2, Math.min(w, h) * 0.2, w / 2, h / 2, Math.max(w, h) * 0.7)
                g.addColorStop(0, "rgba(0,0,0,0)"); g.addColorStop(1, "rgba(0,0,0,0.35)")
                ctx.fillStyle = g; ctx.fillRect(0, 0, w, h)
            } else if (f === "neon") {                // double rim: a hot line and a soft one inside it
                ctx.lineWidth = 1
                ctx.strokeStyle = css(pr, 0.38); rr(ctx, 3.5, 3.5, w - 7, h - 7, R - 3); ctx.stroke()
                ctx.strokeStyle = css(sc, 0.2); rr(ctx, 6.5, 6.5, w - 13, h - 13, R - 6); ctx.stroke()
                const g = ctx.createLinearGradient(0, 0, 0, h)
                g.addColorStop(0, css(pr, 0.14)); g.addColorStop(0.35, css(pr, 0)); g.addColorStop(1, css(pr, 0.10))
                rr(ctx, 0, 0, w, h, R); ctx.clip(); ctx.fillStyle = g; ctx.fillRect(0, 0, w, h)
            } else if (f === "frost") {               // cold sheen, brighter at the top
                const g = ctx.createLinearGradient(0, 0, 0, h)
                g.addColorStop(0, "rgba(255,255,255,0.20)"); g.addColorStop(0.6, "rgba(255,255,255,0.04)"); g.addColorStop(1, "rgba(255,255,255,0.10)")
                rr(ctx, 0, 0, w, h, R); ctx.clip(); ctx.fillStyle = g; ctx.fillRect(0, 0, w, h)
            } else if (f === "obsidian") {            // black glass with a single bright hairline on top
                rr(ctx, 0, 0, w, h, R); ctx.clip()
                const g = ctx.createLinearGradient(0, 0, 0, h * 0.5)
                g.addColorStop(0, "rgba(255,255,255,0.07)"); g.addColorStop(1, "rgba(255,255,255,0)")
                ctx.fillStyle = g; ctx.fillRect(0, 0, w, h * 0.5)
                const l = ctx.createLinearGradient(0, 0, w, 0)
                l.addColorStop(0, "rgba(255,255,255,0)"); l.addColorStop(0.5, css(pr, 0.55)); l.addColorStop(1, "rgba(255,255,255,0)")
                ctx.fillStyle = l; ctx.fillRect(0, 1, w, 1)
            } else if (f === "dots") {                // comic halftone, dots grow toward the bottom-right
                const step = Math.max(5, Math.round(Theme.px(6)))
                ctx.fillStyle = "rgba(0,0,0,0.16)"
                for (let y = step / 2; y < h; y += step) {
                    for (let x = step / 2 + ((Math.round(y / step) % 2) ? step / 2 : 0); x < w; x += step) {
                        const t = Math.min(1, (x / w + y / h) / 2)
                        const r = t * step * 0.42
                        if (r < 0.4) continue
                        ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill()
                    }
                }
            } else if (f === "ruled") {               // notebook paper: blue rules, red margin
                const step = Math.max(8, Math.round(Theme.px(9)))
                ctx.fillStyle = "rgba(58,106,176,0.26)"
                for (let y = step + Math.round(Theme.px(3)); y < h; y += step) ctx.fillRect(0, y, w, 1)
                ctx.fillStyle = "rgba(208,80,74,0.45)"; ctx.fillRect(Math.round(Theme.px(16)), 0, 1, h)
            } else if (f === "bevel") {               // win95 raised edge: light top-left, dark bottom-right
                ctx.fillStyle = "#ffffff"; ctx.fillRect(0, 0, w, 2); ctx.fillRect(0, 0, 2, h)
                ctx.fillStyle = "#808080"; ctx.fillRect(0, h - 2, w, 2); ctx.fillRect(w - 2, 0, 2, h)
                ctx.fillStyle = "#404040"; ctx.fillRect(0, h - 1, w, 1); ctx.fillRect(w - 1, 0, 1, h)
            } else if (f === "hazard") {              // caution tape along the bottom edge
                const band = Math.max(3, Math.round(Theme.px(4))), step = Math.max(6, Math.round(Theme.px(8)))
                ctx.fillStyle = "#111111"; ctx.fillRect(0, h - band, w, band)
                ctx.save(); ctx.beginPath(); ctx.rect(0, h - band, w, band); ctx.clip()
                ctx.fillStyle = "#f5c400"
                for (let x = -band; x < w + band; x += step) {
                    ctx.beginPath(); ctx.moveTo(x, h); ctx.lineTo(x + step / 2, h); ctx.lineTo(x + step / 2 + band, h - band); ctx.lineTo(x + band, h - band); ctx.closePath(); ctx.fill()
                }
                ctx.restore()
            } else if (f === "lcd") {                 // handheld LCD pixel grid
                const step = Math.max(2, Math.round(Theme.px(2)))
                ctx.fillStyle = "rgba(15,56,15,0.13)"
                for (let x = 0; x < w; x += step) ctx.fillRect(x, 0, 1, h)
                for (let y = 0; y < h; y += step) ctx.fillRect(0, y, w, 1)
            } else if (f === "deco") {                // art deco: gold inner frame with notched corners
                ctx.lineWidth = 1
                ctx.strokeStyle = "rgba(212,175,55,0.6)"; ctx.strokeRect(4.5, 4.5, w - 9, h - 9)
                ctx.strokeStyle = "rgba(212,175,55,0.25)"; ctx.strokeRect(7.5, 7.5, w - 15, h - 15)
                ctx.fillStyle = "rgba(212,175,55,0.8)"
                const c = Math.round(Theme.px(3))
                for (const p of [[4, 4], [w - 4 - c, 4], [4, h - 4 - c], [w - 4 - c, h - 4 - c]]) ctx.fillRect(p[0], p[1], c, c)
            } else if (f === "chalk") {               // chalkboard: dashed chalk line and a dusty smudge
                const g = ctx.createRadialGradient(w * 0.7, h * 0.3, 0, w * 0.7, h * 0.3, Math.max(w, h) * 0.6)
                g.addColorStop(0, "rgba(255,255,255,0.07)"); g.addColorStop(1, "rgba(255,255,255,0)")
                ctx.fillStyle = g; ctx.fillRect(0, 0, w, h)
                ctx.setLineDash([5, 4]); ctx.lineWidth = 1.2
                ctx.strokeStyle = "rgba(255,255,255,0.4)"; rr(ctx, 3.5, 3.5, w - 7, h - 7, Math.max(0, R - 3)); ctx.stroke()
            } else if (f === "aurora") {              // palette-coloured northern lights drifting across the glass
                rr(ctx, 0, 0, w, h, R); ctx.clip()
                const g = ctx.createLinearGradient(0, 0, w, h * 0.6)
                g.addColorStop(0, css(pr, 0.30)); g.addColorStop(0.5, css(sc, 0.18)); g.addColorStop(1, css(te, 0.30))
                ctx.fillStyle = g; ctx.fillRect(0, 0, w, h)
                const v = ctx.createLinearGradient(0, 0, 0, h)
                v.addColorStop(0, "rgba(0,0,0,0.0)"); v.addColorStop(1, "rgba(0,0,0,0.25)")
                ctx.fillStyle = v; ctx.fillRect(0, 0, w, h)
            } else if (f === "gloss") {               // gummy candy highlight
                const g = ctx.createLinearGradient(0, 0, 0, h * 0.55)
                g.addColorStop(0, "rgba(255,255,255,0.65)"); g.addColorStop(1, "rgba(255,255,255,0)")
                rr(ctx, 3, 3, w - 6, h * 0.5, Math.max(0, R - 3)); ctx.fillStyle = g; ctx.fill()
            } else if (f === "pixel") {               // 8-bit: dithered strip along the bottom
                const px2 = Math.max(2, Math.round(Theme.px(2))), rows = 3
                ctx.fillStyle = css(pr, 0.28)
                for (let r = 0; r < rows; r++)
                    for (let x = (r % 2) * px2; x < w; x += px2 * 2) ctx.fillRect(x, h - (rows - r) * px2, px2, px2)
            } else if (f === "vapor") {               // synthwave: pink sky into a perspective grid
                rr(ctx, 0, 0, w, h, R); ctx.clip()
                const g = ctx.createLinearGradient(0, 0, 0, h)
                g.addColorStop(0, css(te, 0.0)); g.addColorStop(0.55, css(sc, 0.12)); g.addColorStop(1, css(pr, 0.30))
                ctx.fillStyle = g; ctx.fillRect(0, 0, w, h)
                ctx.fillStyle = css(te, 0.35)
                let y = h * 0.55, gap = 2
                while (y < h) { ctx.fillRect(0, y, w, 1); y += gap; gap *= 1.55 }
                ctx.strokeStyle = css(te, 0.22); ctx.lineWidth = 1; ctx.beginPath()
                for (let i = -6; i <= 6; i++) { ctx.moveTo(w / 2 + i * 4, h * 0.55); ctx.lineTo(w / 2 + i * w * 0.09, h) }
                ctx.stroke()
            }
        }
    }
}
