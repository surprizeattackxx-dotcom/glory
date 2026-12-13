.pragma library
.import "h.js" as H
// Conway's Game of Life; reseeds when it settles
function make() {
    const C = 150, R = 40
    let g = null, gen = 0, last = 0, same = 0
    function init() {
        const r = H.rng(H.seedNow())
        g = Array.from({ length: R }, () => Array.from({ length: C }, () => r() < 0.28 ? 1 : 0))
        gen = 0; last = 0; same = 0
    }
    return {
        full: true, cols: C, rows: R, fps: 7, init: init,
        frame: function (n) {
            if (!g) init()
            const nx = Array.from({ length: R }, () => new Array(C).fill(0))
            let alive = 0, changed = 0
            for (let y = 0; y < R; y++) for (let x = 0; x < C; x++) {
                let s = 0
                for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++)
                    if (dx || dy) s += g[(y + dy + R) % R][(x + dx + C) % C]
                const v = g[y][x] ? (s === 2 || s === 3 ? 1 : 0) : (s === 3 ? 1 : 0)
                nx[y][x] = v; alive += v; if (v !== g[y][x]) changed++
            }
            g = nx; gen++
            same = (alive === last || changed < 6) ? same + 1 : 0
            last = alive
            const out = nx.map(row => row.map(v => v ? "o" : " ").join("")).join("\n")
            if (same > 12 || gen > 500 || alive < 20) init()
            return out
        }
    }
}
