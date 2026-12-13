.pragma library
.import "h.js" as H
// countdown, ignition, liftoff
function make() {
    const W = 34, Ht = 28, GROUND = 26, LOOP = 270
    const ROCKET = ["    /\\    ", "   /  \\   ", "  | () |  ", "  |    |  ", "  |GLRY|  ", "  /|  |\\  ", " /_|__|_\\ "]
    const FLAME = [["   \\||/   ", "    \\/    "], ["    ||    ", "    \\/    "], ["   (||)   ", "    ()    "]]
    return {
        full: false, cols: W, rows: Ht, fps: 12,
        frame: function (n) {
            const t = n % LOOP, g = H.grid(W, Ht, " ")
            for (let x = 0; x < W; x++) g[GROUND + 1][x] = "="
            H.stamp(g, 2, GROUND - 9, ["|-|", "| |", "|-|", "| |", "|-|", "| |", "|-|", "| |", "|=|", "| |"])
            let rise = 0
            if (t >= 90) rise = Math.floor(Math.pow((t - 90) / 150, 2) * 40)
            const shake = t >= 60 && t < 90 ? (t % 2 ? 1 : 0) : 0
            const bottom = GROUND - rise
            const x0 = 12 + shake
            if (t >= 60 && t < 240) {
                const f = FLAME[Math.floor(t / 2) % 3]
                H.stamp(g, x0, bottom + 1, f)
                if (t < 150) for (let k = 0; k < 7; k++) H.put(g, 3 + Math.floor(Math.sin(t * 0.3 + k) * 2) + k * 4, GROUND, (k + t) % 3 ? "(  )" : " () ")
                if (rise > 0) for (let k = 1; k < 9; k++) { const yy = bottom + 3 + k * 2; if (yy < GROUND) H.put(g, x0 + 3 + Math.round(Math.sin(k + t * 0.2)), yy, ["@", "O", "o", "o", ".", ".", ":", ".", " "][k - 1]) }
            }
            if (t < 240) H.stamp(g, x0, bottom - ROCKET.length + 1, ROCKET)
            if (t < 60) H.put(g, 12, 3, "T-minus " + Math.max(0, 5 - Math.floor(t / 12)))
            else if (t < 90) H.put(g, 12, 3, "ignition")
            else if (t < 240) H.put(g, 12, 3, "liftoff!")
            else {
                const st = H.rng(11)
                for (let k = 0; k < 24; k++) g[Math.floor(st() * (Ht - 2))][Math.floor(st() * W)] = (t + k) % 5 ? "." : "*"
                H.put(g, 8, 13, "orbit achieved. good job.")
            }
            return H.join(g)
        }
    }
}
