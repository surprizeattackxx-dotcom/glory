.pragma library
.import "h.js" as H
// rain on a window: drops stall, then run down the glass leaving a wet trail
function make() {
    const C = 150, R = 40
    let wet = null, drops = null, still = null, r = null
    function init() {
        r = H.rng(H.seedNow())
        wet = Array.from({ length: R }, () => new Array(C).fill(0)); drops = []
        still = Array.from({ length: 110 }, () => ({ x: Math.floor(r() * C), y: Math.floor(r() * R), c: r() < 0.3 ? "o" : "." }))
    }
    return {
        full: true, cols: C, rows: R, fps: 14, init: init,
        frame: function (n) {
            if (!wet) init()
            if (drops.length < 46 && r() < 0.5) drops.push({ x: Math.floor(r() * C), y: Math.floor(r() * R * 0.6), big: r() < 0.35 })
            for (let i = drops.length - 1; i >= 0; i--) {
                const d = drops[i]
                wet[d.y][d.x] = 1
                if (r() < (d.big ? 0.5 : 0.25)) { d.y++; if (r() < 0.2) d.x = H.clamp(d.x + (r() < 0.5 ? -1 : 1), 0, C - 1) }
                if (d.y >= R) drops.splice(i, 1)
            }
            const g = H.grid(C, R, " ")
            for (let y = 0; y < R; y++) for (let x = 0; x < C; x++) {
                const v = wet[y][x]
                if (v > 0.03) { g[y][x] = v > 0.6 ? ":" : v > 0.25 ? "'" : "."; wet[y][x] = v * 0.94 }
            }
            for (const s of still) if (g[s.y][s.x] === " ") g[s.y][s.x] = s.c
            for (const d of drops) g[d.y][d.x] = d.big ? "O" : "o"
            return H.join(g)
        }
    }
}
