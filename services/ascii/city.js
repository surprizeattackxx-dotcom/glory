.pragma library
.import "h.js" as H
// a night skyline with windows that switch on and off
function make() {
    const W = 80, Ht = 24
    let blds = null, r = null, stars = null
    function init() {
        r = H.rng(H.seedNow())
        blds = []
        let x = 0
        while (x < W - 5) {
            const w = Math.min(W - x, 6 + Math.floor(r() * 5)), h = 5 + Math.floor(r() * 12)
            const b = { x: x, w: w, h: h, win: [], ant: r() < 0.3 }
            for (let j = 0; j < Math.floor((h - 2) / 2); j++) for (let i = 0; i < Math.floor((w - 2) / 2); i++) b.win.push({ i: i, j: j, on: r() < 0.45 })
            blds.push(b); x += w - 1
        }
        stars = Array.from({ length: 22 }, () => ({ x: Math.floor(r() * W), y: Math.floor(r() * 7), p: r() * 6 }))
    }
    return {
        full: false, cols: W, rows: Ht, fps: 4, init: init,
        frame: function (n) {
            if (!blds) init()
            const g = H.grid(W, Ht, " ")
            for (const s of stars) g[s.y][s.x] = Math.sin(n * 0.5 + s.p) > 0.3 ? "*" : "."
            H.stamp(g, W - 12, 1, ["  _.", " ( )", "  `-"])
            const ground = Ht - 1
            for (const b of blds) {
                const top = ground - b.h
                H.put(g, b.x, top, "+" + "-".repeat(b.w - 2) + "+")
                for (let y = top + 1; y < ground; y++) { g[y][b.x] = "|"; g[y][b.x + b.w - 1] = "|"; for (let x = b.x + 1; x < b.x + b.w - 1; x++) g[y][x] = " " }
                if (b.ant) { g[top - 1][b.x + Math.floor(b.w / 2)] = "|"; g[top - 2][b.x + Math.floor(b.w / 2)] = (n % 6 < 3) ? "*" : "." }
                if (r() < 0.25 && b.win.length) { const w = b.win[Math.floor(r() * b.win.length)]; w.on = !w.on }
                for (const w of b.win) g[top + 2 + w.j * 2][b.x + 1 + w.i * 2] = w.on ? "#" : "."
            }
            for (let x = 0; x < W; x++) g[ground][x] = "="
            const px = (n * 0.6) % (W + 40) - 20
            H.stamp(g, px, 3, ["-==o>"])
            return H.join(g)
        }
    }
}
