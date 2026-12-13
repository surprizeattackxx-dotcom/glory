.pragma library
.import "h.js" as H
// a maze carves itself, then floods from the entrance
function make() {
    const MW = 74, MH = 19, C = MW * 2 + 1, R = MH * 2 + 1
    let g, seen, stack, vis, phase, front, hold, r = null
    function init() {
        r = H.rng(H.seedNow())
        g = H.grid(C, R, "#"); seen = Array.from({ length: R }, () => new Uint8Array(C))
        vis = Array.from({ length: MH }, () => new Uint8Array(MW))
        stack = [[0, 0]]; vis[0][0] = 1; g[1][1] = " "; phase = 0; front = []; hold = 0
    }
    function carve() {
        const [cx, cy] = stack[stack.length - 1]
        const nb = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(d => { const x = cx + d[0], y = cy + d[1]; return x >= 0 && y >= 0 && x < MW && y < MH && !vis[y][x] })
        if (!nb.length) { stack.pop(); return }
        const d = nb[Math.floor(r() * nb.length)], nx = cx + d[0], ny = cy + d[1]
        vis[ny][nx] = 1; g[ny * 2 + 1][nx * 2 + 1] = " "; g[cy * 2 + 1 + d[1]][cx * 2 + 1 + d[0]] = " "
        stack.push([nx, ny])
    }
    function flood() {
        const next = []
        for (const [x, y] of front) for (const d of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
            const nx = x + d[0], ny = y + d[1]
            if (nx >= 0 && ny >= 0 && nx < C && ny < R && g[ny][nx] === " " && !seen[ny][nx]) { seen[ny][nx] = 1; next.push([nx, ny]) }
        }
        front = next
    }
    return {
        full: true, cols: C, rows: R, fps: 14, init: init,
        frame: function (n) {
            if (!g) init()
            if (phase === 0) { for (let i = 0; i < 26 && stack.length; i++) carve(); if (!stack.length) { phase = 1; front = [[1, 1]]; seen[1][1] = 1 } }
            else if (phase === 1) { flood(); flood(); if (!front.length) { phase = 2; hold = 70 } }
            else if (--hold <= 0) init()
            const out = g.map((row, y) => row.map((ch, x) => ch === " " && seen[y][x] ? "." : ch))
            if (phase === 0 && stack.length) { const [cx, cy] = stack[stack.length - 1]; out[cy * 2 + 1][cx * 2 + 1] = "@" }
            for (const [x, y] of front) out[y][x] = "@"
            return out.map(row => row.join("")).join("\n")
        }
    }
}
