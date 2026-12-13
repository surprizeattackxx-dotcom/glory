.pragma library
// slow plasma bands, like northern lights
function make() {
    const C = 150, R = 40, ramp = " .'`^\",:;Il!i><~+_-?][}{1)(|/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$"
    return {
        full: true, cols: C, rows: R, fps: 10,
        frame: function (n) {
            const t = n * 0.05, out = []
            for (let y = 0; y < R; y++) {
                let line = ""
                for (let x = 0; x < C; x++) {
                    let v = Math.sin(x * 0.07 + t) + Math.sin(y * 0.22 - t * 1.3 + Math.sin(x * 0.03 + t * 0.5) * 2) + Math.sin((x + y) * 0.05 + t * 0.7)
                    v = (v + 3) / 6
                    const band = Math.max(0, 1 - Math.abs(y / R - (0.5 + 0.28 * Math.sin(x * 0.02 + t * 0.4))) * 3.2)
                    line += ramp[Math.floor(Math.max(0, Math.min(0.999, v * band * 1.3)) * 22)]
                }
                out.push(line)
            }
            return out.join("\n")
        }
    }
}
