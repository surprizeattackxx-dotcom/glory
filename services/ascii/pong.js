.pragma library
.import "h.js" as H
// two computers playing pong, not very well
function make() {
    const W = 70, Ht = 20, PH = 5
    let bx, by, vx, vy, ly, ry, sl, sr, r = null, hold = 0
    function serve(dir) { bx = W / 2; by = Ht / 2 + (r() * 6 - 3); vx = 0.9 * dir; vy = (r() < 0.5 ? -1 : 1) * (0.2 + r() * 0.35); hold = 14 }
    function init() { r = H.rng(H.seedNow()); ly = ry = Ht / 2; sl = sr = 0; serve(r() < 0.5 ? -1 : 1) }
    function track(p, speed) {
        const aim = by + (r() - 0.5) * 2.2
        return H.clamp(p + H.clamp(aim - p, -speed, speed), PH / 2, Ht - PH / 2)
    }
    return {
        full: false, cols: W, rows: Ht + 2, fps: 20, init: init,
        frame: function (n) {
            if (!r) init()
            if (hold > 0) hold--
            else {
                bx += vx; by += vy
                if (by < 0.5) { by = 0.5; vy = Math.abs(vy) }
                if (by > Ht - 1.5) { by = Ht - 1.5; vy = -Math.abs(vy) }
                ly = track(ly, vx < 0 ? 0.62 : 0.15); ry = track(ry, vx > 0 ? 0.62 : 0.15)
                if (bx <= 2 && vx < 0) {
                    if (Math.abs(by - ly) <= PH / 2 + 0.4) { vx = Math.abs(vx) * 1.02; vy += (by - ly) * 0.18 } else if (bx < 0) { sr++; serve(1) }
                }
                if (bx >= W - 3 && vx > 0) {
                    if (Math.abs(by - ry) <= PH / 2 + 0.4) { vx = -Math.abs(vx) * 1.02; vy += (by - ry) * 0.18 } else if (bx > W - 1) { sl++; serve(-1) }
                }
                vx = H.clamp(vx, -1.6, 1.6); vy = H.clamp(vy, -0.9, 0.9)
            }
            const g = H.grid(W, Ht + 2, " ")
            for (let x = 0; x < W; x++) { g[0][x] = "="; g[Ht + 1][x] = "=" }
            for (let y = 1; y <= Ht; y += 2) g[y][W / 2] = ":"
            for (let k = -2; k <= 2; k++) {
                g[1 + Math.round(ly) + k < 1 ? 1 : 1 + Math.min(Ht - 1, Math.round(ly) + k)][1] = "#"
                g[1 + Math.min(Ht - 1, Math.max(0, Math.round(ry) + k))][W - 2] = "#"
            }
            H.put(g, W / 2 - 6, 1, String(sl).padStart(3) + "  :  " + String(sr).padEnd(3))
            const bxx = Math.floor(bx), byy = 1 + Math.floor(by)
            if (byy > 0 && byy <= Ht) H.put(g, bxx, byy, "O")
            return H.join(g)
        }
    }
}
