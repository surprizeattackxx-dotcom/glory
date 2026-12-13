.pragma library
.import "h.js" as H
// a spirograph that slowly changes shape, leaving a fading trail
function make() {
    const W = 62, Ht = 27, N = 520
    return {
        full: false, cols: W, rows: Ht, fps: 20,
        frame: function (n) {
            const g = H.grid(W, Ht, " "), r = 0.34 + 0.2 * Math.sin(n * 0.0035), d = 0.85
            for (let i = N - 1; i >= 0; i--) {
                const s = n * 0.16 - i * 0.035, k = (1 - r) / r
                const x = (1 - r) * Math.cos(s) + d * r * Math.cos(k * s), y = (1 - r) * Math.sin(s) - d * r * Math.sin(k * s)
                const px = Math.round(W / 2 + x * 29), py = Math.round(Ht / 2 - 0.5 + y * 12.5)
                if (px >= 0 && px < W && py >= 0 && py < Ht) g[py][px] = i < 8 ? "@" : i < 50 ? "#" : i < 140 ? "*" : i < 280 ? "+" : "."
            }
            return H.join(g)
        }
    }
}
