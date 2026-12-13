.pragma library
.import "h.js" as H
// flying through stars
function make() {
    const C = 150, R = 40, N = 260
    let st = null, r = null
    function spawn(s, far) { s.x = r() * 2 - 1; s.y = r() * 2 - 1; s.z = far ? 0.6 + r() * 0.4 : 0.05 + r() * 0.95 }
    function init() { r = H.rng(H.seedNow()); st = Array.from({ length: N }, () => { const s = {}; spawn(s, false); return s }) }
    const sx = (s, z) => Math.floor(C / 2 + s.x / z * C * 0.045), sy = (s, z) => Math.floor(R / 2 + s.y / z * R * 0.045)
    return {
        full: true, cols: C, rows: R, fps: 20, init: init,
        frame: function (n) {
            if (!st) init()
            const g = H.grid(C, R, " ")
            for (const s of st) {
                s.z -= 0.014
                const x = sx(s, s.z), y = sy(s, s.z)
                if (s.z < 0.04 || x < 0 || x >= C || y < 0 || y >= R) { spawn(s, true); continue }
                const tx = sx(s, s.z + 0.04), ty = sy(s, s.z + 0.04)
                if (tx >= 0 && tx < C && ty >= 0 && ty < R) g[ty][tx] = "."
                g[y][x] = s.z > 0.6 ? "." : s.z > 0.35 ? "+" : s.z > 0.18 ? "*" : "#"
            }
            return H.join(g)
        }
    }
}
