.pragma library
.import "h.js" as H
// the screensaver that waits for a corner hit
function make() {
    const C = 150, R = 40, BW = 15, BH = 5
    const LOGO = [".-------------.", "|   G L O R Y |", "|  -- -- -- -- |", "'-------------'"]
    let x, y, vx, vy, hits = 0, flash = 0
    function init() { x = 20 + Math.random() * 80; y = 6 + Math.random() * 20; vx = 0.9; vy = 0.45; hits = 0; flash = 0 }
    return {
        full: true, cols: C, rows: R, fps: 15, init: init,
        frame: function (n) {
            if (x === undefined) init()
            x += vx; y += vy
            let bx = false, by = false
            if (x <= 0) { x = 0; vx = Math.abs(vx); bx = true }
            if (x >= C - BW) { x = C - BW; vx = -Math.abs(vx); bx = true }
            if (y <= 0) { y = 0; vy = Math.abs(vy); by = true }
            if (y >= R - BH + 1) { y = R - BH + 1; vy = -Math.abs(vy); by = true }
            if (bx && by) { hits++; flash = 30 }
            if (flash > 0) flash--
            const g = H.grid(C, R, " ")
            H.stamp(g, x, y, LOGO.map(l => l.padEnd(BW)))
            H.put(g, 2, R - 1, "corner hits: " + hits)
            if (flash > 0) H.put(g, C / 2 - 6, R / 2, flash % 6 < 3 ? "* CORNER! *" : "  CORNER!  ")
            return H.join(g)
        }
    }
}
