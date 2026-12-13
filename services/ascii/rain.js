.pragma library
.import "h.js" as H
// falling code, the density of the character standing in for brightness
function make() {
    const C = 150, R = 40, glyphs = "01abcdefghijklmnopqrstuvwxyz$%&*+=<>"
    let cs = [], r = null
    function fresh(c, top) { c.y = top ? r() * 60 - 20 : -r() * 20; c.v = 0.25 + r() * 0.75; c.len = 8 + Math.floor(r() * 22) }
    function init() { r = H.rng(H.seedNow()); cs = Array.from({ length: C }, () => { const c = {}; fresh(c, true); return c }) }
    return {
        full: true, cols: C, rows: R, fps: 12, init: init,
        frame: function (n) {
            if (!r) init()
            const g = H.grid(C, R, " ")
            for (let x = 0; x < C; x++) {
                const c = cs[x]; c.y += c.v
                if (c.y - c.len > R) fresh(c, false)
                for (let k = 0; k < c.len; k++) {
                    const y = Math.floor(c.y) - k
                    if (y < 0 || y >= R) continue
                    g[y][x] = k === 0 ? "#" : k < 3 ? glyphs[Math.floor(r() * glyphs.length)] : k < c.len * 0.5 ? "+" : k < c.len * 0.8 ? ":" : "."
                }
            }
            return H.join(g)
        }
    }
}
