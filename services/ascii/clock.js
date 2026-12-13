.pragma library
.import "h.js" as H
// an analog clock that tells the real time
function make() {
    const W = 47, Ht = 25, CX = 23, CY = 11, RX = 21, RY = 10.5
    function line(g, ang, len, ch) {
        const steps = Math.ceil(len * RY * 2)
        for (let i = 1; i <= steps; i++) {
            const f = i / steps * len
            H.put(g, Math.round(CX + Math.sin(ang) * f * RX), Math.round(CY - Math.cos(ang) * f * RY), ch)
        }
    }
    return {
        full: false, cols: W, rows: Ht, fps: 2,
        frame: function (n) {
            const d = new Date(), g = H.grid(W, Ht, " ")
            for (let m = 0; m < 60; m++) {
                const a = m / 60 * Math.PI * 2
                H.put(g, Math.round(CX + Math.sin(a) * RX), Math.round(CY - Math.cos(a) * RY), m % 5 ? "." : "#")
            }
            H.put(g, CX - 1, 0, "12"); H.put(g, W - 3, CY, "3"); H.put(g, CX, Ht - 4, "6"); H.put(g, 1, CY, "9")
            const s = d.getSeconds() + d.getMilliseconds() / 1000, m = d.getMinutes() + s / 60, h = (d.getHours() % 12) + m / 60
            line(g, h / 12 * Math.PI * 2, 0.5, "#")
            line(g, m / 60 * Math.PI * 2, 0.78, "*")
            line(g, s / 60 * Math.PI * 2, 0.9, ":")
            H.put(g, CX, CY, "O")
            const p = n => String(n).padStart(2, "0")
            H.put(g, CX - 4, Ht - 1, p(d.getHours()) + ":" + p(d.getMinutes()) + ":" + p(d.getSeconds()))
            return H.join(g)
        }
    }
}
