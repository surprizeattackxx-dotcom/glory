.pragma library
.import "h.js" as H
// a campfire (doom-fire style heat map) on a log pile
function make() {
    const W = 60, FH = 21, ramp = " .,:;+*xX#%@"
    const LOGS = ["               ,~~~~~~~~~~~~~~~~~~~~~~~~~~~~,", "          ___==(______________________________)==___", "         (_____)   '-'-'-'-'-'-'-'-'-'-'-'-'   (_____)", "                \\_________________________/"]
    let heat = null
    const shade = v => ramp[Math.min(ramp.length - 1, Math.floor(v * ramp.length))]
    function step() {
        for (let x = 0; x < W; x++) {
            const mid = 1 - Math.abs(x - W / 2) / (W / 2)
            heat[FH - 1][x] = Math.random() < 0.88 ? Math.min(1, (0.55 + Math.random() * 0.5) * Math.pow(mid, 0.55)) : 0
        }
        for (let y = 0; y < FH - 1; y++) for (let x = 0; x < W; x++) {
            const a = heat[y + 1][x], b = heat[y + 1][Math.max(0, x - 1)], c = heat[y + 1][Math.min(W - 1, x + 1)], d = y + 2 < FH ? heat[y + 2][x] : a
            heat[y][x] = Math.max(0, (a * 2 + b + c + d) / 5 - 0.045 - Math.random() * 0.03)
        }
    }
    function init() { heat = Array.from({ length: FH }, () => new Array(W).fill(0)); for (let i = 0; i < 30; i++) step() }
    return {
        full: false, cols: W, rows: FH + LOGS.length, fps: 14, init: init,
        frame: function (n) {
            if (!heat) init()
            step()
            return heat.map(row => row.map(shade).join("")).concat(LOGS).join("\n")
        }
    }
}
