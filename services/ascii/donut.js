.pragma library
// a spinning torus, the classic
function make() {
    const W = 80, H = 22, lum = ".,-~:;=!*#$@"
    return {
        full: false, cols: W, rows: H, fps: 12,
        frame: function (n) {
            const A = n * 0.045, B = n * 0.02
            const b = new Array(W * H).fill(" "), z = new Array(W * H).fill(0)
            const sa = Math.sin(A), ca = Math.cos(A), sb = Math.sin(B), cb = Math.cos(B)
            for (let j = 0; j < 6.283; j += 0.09) {
                const d = Math.cos(j), f = Math.sin(j), hh = d + 2
                for (let i = 0; i < 6.283; i += 0.036) {
                    const c = Math.sin(i), l = Math.cos(i)
                    const D = 1 / (c * hh * sa + f * ca + 5)
                    const t = c * hh * ca - f * sa
                    const x = Math.floor(40 + 30 * D * (l * hh * cb - t * sb))
                    const y = Math.floor(12 + 15 * D * (l * hh * sb + t * cb))
                    const o = x + W * y
                    const N = Math.floor(8 * ((f * sa - c * d * ca) * cb - c * d * sa - f * ca - l * d * sb))
                    if (y > 0 && y < H && x > 0 && x < W && D > z[o]) { z[o] = D; b[o] = lum[N > 0 ? N : 0] }
                }
            }
            const out = []
            for (let y = 0; y < H; y++) out.push(b.slice(y * W, y * W + W).join(""))
            return out.join("\n")
        }
    }
}
