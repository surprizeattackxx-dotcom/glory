.pragma library
.import "h.js" as H
// a fish tank: fish, bubbles, seaweed
function make() {
    const W = 90, Ht = 24
    const KINDS = [["><(((o>", "<o)))><"], ["><((o>", "<o))><"], ["><>", "<><"], ["><(((('>", "<')))><"], ["><(((*>", "<*)))><"]]
    let fish = [], bub = [], r = null
    const lane = () => 2 + Math.floor(r() * 15)
    function init() {
        r = H.rng(H.seedNow())
        fish = Array.from({ length: 6 }, (_, i) => ({ x: r() * 80, y: lane(), v: (0.25 + r() * 0.6) * (r() < 0.5 ? -1 : 1), s: KINDS[i % KINDS.length] }))
        bub = Array.from({ length: 9 }, () => ({ x: 4 + r() * 82, y: r() * 20, v: 0.15 + r() * 0.3 }))
    }
    return {
        full: false, cols: W, rows: Ht, fps: 8, init: init,
        frame: function (n) {
            if (!r) init()
            const g = H.grid(W, Ht, " ")
            for (let x = 0; x < W; x++) { g[0][x] = "="; g[Ht - 1][x] = "=" }
            for (let y = 1; y < Ht - 1; y++) { g[y][0] = "|"; g[y][W - 1] = "|" }
            for (const b of bub) {
                b.y -= b.v
                if (b.y < 1) { b.y = Ht - 3; b.x = 4 + r() * 82 }
                g[Math.floor(b.y)][Math.floor(b.x + Math.sin(n * 0.2 + b.x) * 0.6)] = Math.floor(b.y) % 2 ? "o" : "O"
            }
            for (let k = 0; k < 6; k++) {
                const x = 8 + k * 14
                for (let j = 0; j < 5 + (k % 3); j++) g[Ht - 2 - j][x + Math.round(Math.sin(n * 0.15 + j * 0.7 + k) * 1.2)] = (j + k) % 2 ? ")" : "("
            }
            for (let x = 1; x < W - 1; x++) if (g[Ht - 2][x] === " ") g[Ht - 2][x] = x % 3 ? "." : ","
            for (const f of fish) {
                f.x += f.v
                if (f.x > W - 10) { f.v = -Math.abs(f.v); f.y = lane() }
                if (f.x < 2) { f.v = Math.abs(f.v); f.y = lane() }
                H.put(g, f.x, f.y, f.v < 0 ? f.s[1] : f.s[0])
            }
            return H.join(g)
        }
    }
}
