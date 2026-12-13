.pragma library
.import "h.js" as H
// snowfall that settles on the ground and slowly melts
function make() {
    const C = 150, R = 40, N = 240
    let fl = null, pile = null, r = null
    const spawn = (f, top) => { f.x = r() * C; f.y = top ? r() * R : -r() * 6; f.v = 0.15 + r() * 0.35; f.p = r() * 6; f.k = r() }
    function init() {
        r = H.rng(H.seedNow()); pile = new Array(C).fill(0)
        fl = Array.from({ length: N }, () => { const f = {}; spawn(f, true); return f })
    }
    return {
        full: true, cols: C, rows: R, fps: 14, init: init,
        frame: function (n) {
            if (!fl) init()
            const g = H.grid(C, R, " ")
            for (const f of fl) {
                f.y += f.v; f.x += Math.sin(n * 0.08 + f.p) * 0.25 + 0.05
                if (f.x >= C) f.x -= C
                if (f.x < 0) f.x += C
                const cx = Math.floor(f.x)
                if (f.y >= R - 1 - pile[cx]) {
                    if (pile[cx] < 5 && r() < 0.6) pile[cx]++
                    spawn(f, false); continue
                }
                if (f.y >= 0) g[Math.floor(f.y)][cx] = f.k < 0.2 ? "*" : f.k < 0.6 ? "+" : "."
            }
            for (let k = 0; k < 2; k++) { const x = Math.floor(r() * C); if (pile[x] > 0) pile[x]-- }
            for (let x = 0; x < C; x++) {
                const h = Math.round((pile[x] + pile[Math.max(0, x - 1)] + pile[Math.min(C - 1, x + 1)]) / 3)
                for (let k = 0; k <= h; k++) g[R - 1 - k][x] = k === h ? "~" : "#"
            }
            return H.join(g)
        }
    }
}
