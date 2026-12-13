.pragma library
.import "h.js" as H
// a bonsai that grows branch by branch, holds, then starts over
function make() {
    const W = 60, Ht = 30, SPEED = 1.2
    let pts = null, end = 0, born = 0
    function grow(r) {
        const out = []
        function branch(x, y, a, len, depth, t) {
            for (let i = 0; i < len; i++) {
                x += Math.sin(a) * 1.8; y -= Math.cos(a) * 0.9
                const aa = Math.abs(a), ch = aa < 0.35 ? "|" : aa < 1.15 ? (a > 0 ? "/" : "\\") : "_"
                out.push({ x: Math.round(x), y: Math.round(y), c: ch, t: t })
                if (depth >= 4) out.push({ x: Math.round(x) + 1, y: Math.round(y), c: ch, t: t })
                t += 1
            }
            if (depth > 0) {
                const kids = depth > 2 || r() < 0.6 ? 2 : 3
                for (let k = 0; k < kids; k++) {
                    const a2 = H.clamp(a + (k - (kids - 1) / 2) * 0.75 + (r() - 0.5) * 0.5, -1.45, 1.45)
                    branch(x, y, a2, Math.max(3, Math.round(len * 0.78)), depth - 1, t)
                }
            } else {
                for (let k = 0; k < 7; k++) out.push({ x: Math.round(x + (r() - 0.5) * 7), y: Math.round(y + (r() - 0.5) * 3), c: "&*%@#"[Math.floor(r() * 5)], t: t + k })
            }
        }
        branch(W / 2, Ht - 5, 0, 7, 5, 0)
        return out
    }
    function init() { pts = grow(H.rng(H.seedNow())); end = Math.max.apply(null, pts.map(p => p.t)); born = 0 }
    return {
        full: false, cols: W, rows: Ht, fps: 12, init: init,
        frame: function (n) {
            if (!pts) init()
            const age = born++ * SPEED, g = H.grid(W, Ht, " ")
            for (const p of pts) if (p.t <= age && p.x >= 0 && p.x < W && p.y >= 0 && p.y < Ht) g[p.y][p.x] = p.c
            H.put(g, W / 2 - 8, Ht - 4, "  .-----------.  ")
            H.put(g, W / 2 - 8, Ht - 3, "  \\___________/  ")
            H.put(g, W / 2 - 8, Ht - 2, "   |_________|   ")
            if (age > end + 150) init()
            return H.join(g)
        }
    }
}
