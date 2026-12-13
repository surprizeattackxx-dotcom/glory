.pragma library
.import "h.js" as H
// a small boat on a swell, under a moon
function make() {
    const W = 84, Ht = 20, SEA = 9
    const BOAT = ["     |\\", "     |_\\", "   __|___\\__", "   \\_______/"]
    const stars = (() => { const r = H.rng(5); return Array.from({ length: 14 }, () => ({ x: Math.floor(r() * W), y: Math.floor(r() * (SEA - 2)), p: r() * 6 })) })()
    const surf = (x, t) => SEA + 1.4 * Math.sin(x * 0.11 + t) + 0.9 * Math.sin(x * 0.27 - t * 1.6) + 0.5 * Math.sin(x * 0.05 + t * 0.7)
    return {
        full: false, cols: W, rows: Ht, fps: 10,
        frame: function (n) {
            const t = n * 0.12, g = H.grid(W, Ht, " ")
            for (const s of stars) g[s.y][s.x] = Math.sin(n * 0.15 + s.p) > 0.5 ? "*" : "."
            H.stamp(g, W - 16, 1, [" _.-.", "(  . )", " `-'"])
            for (let x = 0; x < W; x++) {
                const top = Math.round(surf(x, t))
                for (let y = top; y < Ht; y++) {
                    const d = y - top
                    g[y][x] = d === 0 ? "~" : d === 1 ? ((x + n) % 7 < 3 ? "-" : "~") : d < 4 ? (((x * 3 + y + n) % 5) ? "-" : "~") : ((x + y) % 4 ? "." : ":")
                }
            }
            const bx = 30 + Math.round(Math.sin(t * 0.25) * 14), by = Math.round(surf(bx + 7, t)) - 4
            H.stamp(g, bx, by, BOAT)
            return H.join(g)
        }
    }
}
