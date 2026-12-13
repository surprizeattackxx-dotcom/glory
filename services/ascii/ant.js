.pragma library
.import "h.js" as H
// Langton's ants: chaos, then a highway
function make() {
    const C = 150, R = 40, STEPS = 90, LIMIT = 70000
    const DX = [0, 1, 0, -1], DY = [-1, 0, 1, 0]
    let cell = null, ants = null, total = 0
    function init() {
        cell = Array.from({ length: R }, () => new Uint8Array(C))
        ants = [{ x: Math.floor(C * 0.4), y: Math.floor(R / 2), d: 0 }, { x: Math.floor(C * 0.62), y: Math.floor(R / 2) - 3, d: 2 }]
        total = 0
    }
    return {
        full: true, cols: C, rows: R, fps: 12, init: init,
        frame: function (n) {
            if (!cell) init()
            for (let s = 0; s < STEPS; s++) for (const a of ants) {
                const v = cell[a.y][a.x]
                a.d = (a.d + (v ? 3 : 1)) & 3
                cell[a.y][a.x] = v ? 0 : 1
                a.x = (a.x + DX[a.d] + C) % C; a.y = (a.y + DY[a.d] + R) % R
            }
            total += STEPS
            const g = cell.map(row => Array.from(row, v => v ? "#" : " "))
            for (const a of ants) g[a.y][a.x] = "@"
            const out = H.join(g)
            if (total > LIMIT) init()
            return out
        }
    }
}
