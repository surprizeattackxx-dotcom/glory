.pragma library
.import "h.js" as H
// a lava lamp: metaballs drifting about
function make() {
    const C = 150, R = 40, ramp = " .:-=+*#%@"
    const balls = [[0.31, 0.23, 0, 1, 5.5], [0.17, 0.37, 2, 0, 4.5], [0.23, 0.13, 4, 3, 6], [0.11, 0.29, 1, 5, 4], [0.27, 0.19, 3, 2, 5]]
    return {
        full: true, cols: C, rows: R, fps: 10,
        frame: function (n) {
            const t = n * 0.05, P = balls.map(b => ({ x: C / 2 + Math.sin(t * b[0] * 3 + b[2]) * C * 0.28, y: R / 2 + Math.cos(t * b[1] * 3 + b[3]) * R * 0.36, r2: b[4] * b[4] }))
            const rows = []
            for (let y = 0; y < R; y++) {
                let line = ""
                for (let x = 0; x < C; x++) {
                    let v = 0
                    for (const p of P) { const dx = (x - p.x) * 0.5, dy = y - p.y; v += p.r2 / (dx * dx + dy * dy + 0.5) }
                    line += v < 0.55 ? " " : ramp[Math.min(9, Math.floor((v - 0.55) * 4) + 1)]
                }
                rows.push(line)
            }
            return rows.join("\n")
        }
    }
}
