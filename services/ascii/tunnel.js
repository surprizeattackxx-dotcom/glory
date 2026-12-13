.pragma library
.import "h.js" as H
// flying down a checkered tunnel
function make() {
    const C = 150, R = 40, ramp = " .:-=+*#%@"
    let rad = null, ang = null
    function init() {
        rad = new Float32Array(C * R); ang = new Float32Array(C * R)
        for (let y = 0; y < R; y++) for (let x = 0; x < C; x++) {
            const dx = (x - C / 2) * 0.5, dy = y - R / 2 + 0.5
            rad[y * C + x] = Math.sqrt(dx * dx + dy * dy) + 0.001
            ang[y * C + x] = Math.atan2(dy, dx)
        }
    }
    return {
        full: true, cols: C, rows: R, fps: 14, init: init,
        frame: function (n) {
            if (!rad) init()
            const t = n * 0.09, rows = []
            for (let y = 0; y < R; y++) {
                let line = ""
                for (let x = 0; x < C; x++) {
                    const i = y * C + x, r = rad[i]
                    const u = ang[i] / Math.PI * 6 + t * 0.35 + r * 0.02, v = 14 / r + t * 1.6
                    const cell = (Math.floor(u) + Math.floor(v)) & 1
                    const lit = H.clamp(r / 14, 0, 1)
                    line += cell ? ramp[Math.floor(lit * 9)] : (lit > 0.55 ? "." : " ")
                }
                rows.push(line)
            }
            return rows.join("\n")
        }
    }
}
