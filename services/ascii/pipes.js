.pragma library
.import "h.js" as H
// pipes that wander until the screen is full, then wipe
function make() {
    const C = 150, R = 40, N = 7, DX = [1, 0, -1, 0], DY = [0, 1, 0, -1]
    let g = null, heads = null, filled = 0, r = null
    function spawn(h) { h.x = Math.floor(r() * C); h.y = Math.floor(r() * R); h.d = Math.floor(r() * 4); h.run = 0 }
    function init() { r = H.rng(H.seedNow()); g = H.grid(C, R, " "); filled = 0; heads = Array.from({ length: N }, () => { const h = {}; spawn(h); return h }) }
    function advance(h) {
        const turn = h.run > 3 && r() < 0.14, nd = turn ? (h.d + (r() < 0.5 ? 1 : 3)) & 3 : h.d
        const nx = h.x + DX[nd] * (nd % 2 ? 1 : 2), ny = h.y + DY[nd]
        if (nx < 0 || ny < 0 || nx >= C || ny >= R || g[ny][nx] !== " ") { spawn(h); return }
        if (turn) { g[h.y][h.x] = "+"; h.run = 0 } else h.run++
        if (nd % 2) { g[ny][nx] = "|" } else { g[ny][nx] = "-"; const mx = h.x + DX[nd]; if (mx >= 0 && mx < C && g[h.y][mx] === " ") g[h.y][mx] = "-" }
        filled++
        h.x = nx; h.y = ny; h.d = nd
    }
    return {
        full: true, cols: C, rows: R, fps: 24, init: init,
        frame: function (n) {
            if (!g) init()
            for (const h of heads) advance(h)
            const out = g.map(row => row.slice())
            for (const h of heads) out[h.y][h.x] = "@"
            if (filled > C * R * 0.22) init()
            return H.join(out)
        }
    }
}
