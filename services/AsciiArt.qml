pragma Singleton
import QtQuick
import Quickshell
import qs.core

// ASCII art for the screensaver. One shared frame (every monitor shows the same text), computed only while the screensaver is up.
// A scene is { full, cols, rows, fps, init(), frame(n) -> string }.
//   full  = fills the screen behind the clock (rain, life, aurora); otherwise a block that drifts around like the clock.
// Everything is procedural or tiny hand-made frames, so there is nothing to ship and it never repeats exactly.
Singleton {
    id: root
    property bool running: false                       // set by Screensaver while it is active
    property string name: "donut"
    property string text: ""
    property int frameNo: 0
    readonly property var scene: scenes[name] ?? scenes.donut
    readonly property bool full: scene.full === true
    readonly property int cols: scene.cols
    readonly property int rows: scene.rows
    readonly property var names: Object.keys(scenes)
    readonly property string pick: Config.s.screensaverScene

    function begin() {
        const want = pick
        if (want !== "mix" && scenes[want]) name = want
        else name = names[Math.floor(Math.random() * names.length)]
        scene.init && scene.init()
        frameNo = 0; text = scene.frame(0)
    }
    function show(n) { if (!scenes[n]) return; name = n; scene.init && scene.init(); frameNo = 0; text = scene.frame(0) }      // test hook, does not touch the saved setting
    function advance() {
        const cur = name
        const others = names.filter(n => n !== cur)
        name = others[Math.floor(Math.random() * others.length)]
        scene.init && scene.init()
        frameNo = 0; text = scene.frame(0)
    }
    onRunningChanged: if (running) begin()
    onPickChanged: if (running) begin()

    Timer {
        interval: Math.round(1000 / root.scene.fps)
        running: root.running
        repeat: true
        onTriggered: { root.frameNo++; root.text = root.scene.frame(root.frameNo) }
    }
    // a "mix" changes scene now and then (nothing sits on the panel for hours)
    Timer { interval: 150000; running: root.running && root.pick === "mix"; repeat: true; onTriggered: root.advance() }

    // ---- helpers ---------------------------------------------------------------------------
    function grid(w, h, ch) { const g = []; for (let y = 0; y < h; y++) g.push(new Array(w).fill(ch)); return g }
    function join(g) { return g.map(r => r.join("")).join("\n") }
    function put(g, x, y, s) {                         // write a string into the grid (clipped)
        if (y < 0 || y >= g.length) return
        for (let i = 0; i < s.length; i++) { const xx = x + i; if (xx >= 0 && xx < g[y].length && s[i] !== "\u00a0") g[y][xx] = s[i] }
    }
    function putLines(g, x, y, lines) { for (let i = 0; i < lines.length; i++) put(g, x, y + i, lines[i]) }
    // small seeded random so scenes can restart the same way
    function rng(seed) { let s = seed >>> 0 || 1; return () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296 } }

    readonly property string ramp: " .:-=+*#%@"

    // ---- state used by the scenes ------------------------------------------------------------
    property var st: ({})

    readonly property var scenes: ({
        // a spinning torus, the classic
        donut: {
            full: false, cols: 80, rows: 22, fps: 12,
            frame: function (n) {
                const w = 80, h = 22, A = n * 0.045, B = n * 0.02
                const b = new Array(w * h).fill(" "), z = new Array(w * h).fill(0)
                const sa = Math.sin(A), ca = Math.cos(A), sb = Math.sin(B), cb = Math.cos(B)
                const lum = ".,-~:;=!*#$@"
                for (let j = 0; j < 6.283; j += 0.09) {
                    const d = Math.cos(j), f = Math.sin(j), hh = d + 2
                    for (let i = 0; i < 6.283; i += 0.036) {
                        const c = Math.sin(i), l = Math.cos(i)
                        const D = 1 / (c * hh * sa + f * ca + 5)
                        const t = c * hh * ca - f * sa
                        const x = Math.floor(40 + 30 * D * (l * hh * cb - t * sb))
                        const y = Math.floor(12 + 15 * D * (l * hh * sb + t * cb))
                        const o = x + w * y
                        const N = Math.floor(8 * ((f * sa - c * d * ca) * cb - c * d * sa - f * ca - l * d * sb))
                        if (y > 0 && y < h && x > 0 && x < w && D > z[o]) { z[o] = D; b[o] = lum[N > 0 ? N : 0] }
                    }
                }
                let out = []
                for (let y = 0; y < h; y++) out.push(b.slice(y * w, y * w + w).join(""))
                return out.join("\n")
            }
        },

        // falling code, the density of the character standing in for brightness
        rain: {
            full: true, cols: 150, rows: 40, fps: 12,
            init: function () {
                const r = root.rng(7)
                root.st.rain = Array.from({ length: 150 }, () => ({ y: r() * 60 - 20, v: 0.25 + r() * 0.75, len: 8 + Math.floor(r() * 22) }))
                root.st.rr = r
            },
            frame: function (n) {
                const cols = 150, rows = 40, g = root.grid(cols, rows, " "), cs = root.st.rain, r = root.st.rr
                const glyphs = "01abcdefghijklmnopqrstuvwxyz$%&*+=<>"
                for (let x = 0; x < cols; x++) {
                    const c = cs[x]; c.y += c.v
                    if (c.y - c.len > rows) { c.y = -r() * 20; c.v = 0.25 + r() * 0.75; c.len = 8 + Math.floor(r() * 22) }
                    for (let k = 0; k < c.len; k++) {
                        const y = Math.floor(c.y) - k
                        if (y < 0 || y >= rows) continue
                        g[y][x] = k === 0 ? "#" : k < 3 ? glyphs[Math.floor(r() * glyphs.length)] : k < c.len * 0.5 ? "+" : k < c.len * 0.8 ? ":" : "."
                    }
                }
                return root.join(g)
            }
        },

        // Conway's Game of Life that reseeds itself when it settles
        life: {
            full: true, cols: 150, rows: 40, fps: 7,
            init: function () {
                const r = root.rng(Date.now() % 100000)
                const c = 150, h = 40
                root.st.life = { g: Array.from({ length: h }, () => Array.from({ length: c }, () => r() < 0.28 ? 1 : 0)), gen: 0, last: 0, same: 0, r: r }
            },
            frame: function (n) {
                const L = root.st.life, c = 150, h = 40
                const nx = Array.from({ length: h }, () => new Array(c).fill(0))
                let alive = 0, changed = 0
                for (let y = 0; y < h; y++) for (let x = 0; x < c; x++) {
                    let s = 0
                    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++)
                        if (dx || dy) s += L.g[(y + dy + h) % h][(x + dx + c) % c]
                    const v = L.g[y][x] ? (s === 2 || s === 3 ? 1 : 0) : (s === 3 ? 1 : 0)
                    nx[y][x] = v; alive += v; if (v !== L.g[y][x]) changed++
                }
                L.g = nx; L.gen++
                L.same = (alive === L.last || changed < 6) ? L.same + 1 : 0
                L.last = alive
                if (L.same > 12 || L.gen > 500 || alive < 20) root.scenes.life.init()
                return nx.map(row => row.map(v => v ? "o" : " ").join("")).join("\n")
            }
        },

        // slow plasma, like northern lights
        aurora: {
            full: true, cols: 150, rows: 40, fps: 10,
            frame: function (n) {
                const t = n * 0.05, cols = 150, rows = 40, ramp = " .'`^\",:;Il!i><~+_-?][}{1)(|/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$"
                const out = []
                for (let y = 0; y < rows; y++) {
                    let line = ""
                    for (let x = 0; x < cols; x++) {
                        let v = Math.sin(x * 0.07 + t) + Math.sin(y * 0.22 - t * 1.3 + Math.sin(x * 0.03 + t * 0.5) * 2)
                                + Math.sin((x + y) * 0.05 + t * 0.7)
                        v = (v + 3) / 6
                        const band = Math.max(0, 1 - Math.abs(y / rows - (0.5 + 0.28 * Math.sin(x * 0.02 + t * 0.4))) * 3.2)
                        const k = Math.floor(Math.max(0, Math.min(0.999, v * band * 1.3)) * 22)
                        line += ramp[k]
                    }
                    out.push(line)
                }
                return out.join("\n")
            }
        },

        // a fish tank
        fish: {
            full: false, cols: 90, rows: 24, fps: 8,
            init: function () {
                const r = root.rng(Date.now() % 9973)
                const R = [["><(((o>", "<o)))><"], ["><((o>", "<o))><"], ["><>", "<><"], ["><(((('>", "<')))><"], ["><(((*>", "<*)))><"]]
                root.st.fish = Array.from({ length: 6 }, (_, i) => ({ x: r() * 80, y: 2 + Math.floor(r() * 15), v: (0.25 + r() * 0.6) * (r() < 0.5 ? -1 : 1), s: R[i % R.length] }))
                root.st.bub = Array.from({ length: 9 }, () => ({ x: 4 + r() * 82, y: r() * 20, v: 0.15 + r() * 0.3 }))
            },
            frame: function (n) {
                const w = 90, h = 24, g = root.grid(w, h, " ")
                for (let x = 0; x < w; x++) { g[0][x] = "="; g[h - 1][x] = "=" }
                for (let y = 1; y < h - 1; y++) { g[y][0] = "|"; g[y][w - 1] = "|" }
                for (const b of root.st.bub) { b.y -= b.v; if (b.y < 1) { b.y = h - 3; b.x = 4 + Math.random() * 82 } g[Math.floor(b.y)][Math.floor(b.x + Math.sin(n * 0.2 + b.x) * 0.6)] = Math.floor(b.y) % 2 ? "o" : "O" }
                for (let k = 0; k < 6; k++) {                               // seaweed
                    const x = 8 + k * 14
                    for (let j = 0; j < 5 + (k % 3); j++) g[h - 2 - j][x + Math.round(Math.sin(n * 0.15 + j * 0.7 + k) * 1.2)] = (j + k) % 2 ? ")" : "("
                }
                for (let x = 1; x < w - 1; x++) g[h - 2][x] = g[h - 2][x] === " " ? (x % 3 ? "." : ",") : g[h - 2][x]
                for (const f of root.st.fish) {
                    f.x += f.v
                    if (f.x > w - 10) { f.v = -Math.abs(f.v); f.y = 2 + Math.floor(Math.random() * 15) }
                    if (f.x < 2) { f.v = Math.abs(f.v); f.y = 2 + Math.floor(Math.random() * 15) }
                    root.put(g, Math.floor(f.x), f.y, f.v < 0 ? f.s[1] : f.s[0])
                }
                return root.join(g)
            }
        },

        // a campfire (doom-fire style heat map)
        fire: {
            full: false, cols: 60, rows: 25, fps: 14,
            init: function () { root.st.heat = Array.from({ length: 21 }, () => new Array(60).fill(0)); for (let i = 0; i < 30; i++) root.scenes.fire.frame(i) },
            frame: function (n) {
                const H = root.st.heat, w = 60, h = 21, ramp = " .,:;+*xX#%@"
                for (let x = 0; x < w; x++) {
                    const mid = 1 - Math.abs(x - w / 2) / (w / 2)
                    H[h - 1][x] = Math.random() < 0.88 ? Math.min(1, (0.55 + Math.random() * 0.5) * Math.pow(mid, 0.55)) : 0
                }
                for (let y = 0; y < h - 1; y++) for (let x = 0; x < w; x++) {
                    const a = H[y + 1][x], b = H[y + 1][Math.max(0, x - 1)], c = H[y + 1][Math.min(w - 1, x + 1)], d = y + 2 < h ? H[y + 2][x] : a
                    H[y][x] = Math.max(0, (a * 2 + b + c + d) / 5 - 0.045 - Math.random() * 0.03)
                }
                const out = []
                for (let y = 0; y < h - 1; y++) out.push(H[y].map(v => ramp[Math.min(ramp.length - 1, Math.floor(v * ramp.length))]).join(""))
                out.push(H[h - 1].map((v, x) => ramp[Math.min(ramp.length - 1, Math.floor(v * ramp.length))]).join(""))
                out.push("               ,~~~~~~~~~~~~~~~~~~~~~~~~~~~~,")
                out.push("          ___==(______________________________)==___")
                out.push("         (_____)   '-'-'-'-'-'-'-'-'-'-'-'-'   (_____)")
                out.push("                \\_________________________/")
                return out.join("\n")
            }
        },

        // a cat that naps, blinks and swishes its tail
        cat: {
            full: false, cols: 30, rows: 10, fps: 3,
            frame: function (n) {
                const blink = (n % 14) === 6 || (n % 14) === 7
                const eyes = blink ? "-.-" : "o.o"
                const tail = ["~", "~", "-", "_", "-", "~"][n % 6]
                const z = ["", " z", " zZ", " zZz", " Z z", "  Z"][Math.floor(n / 2) % 6]
                const ears = (n % 23) === 11 ? "  /|_/|" : "  /\\_/\\"
                return [
                    z.padEnd(14), "",
                    "       " + ears,
                    "      ( " + eyes + " )",
                    "       > ^ <",
                    "      /|   |\\",
                    "     (_|___|_)" + tail + tail,
                    "      ~~~~~~~",
                    "", "  a good cat. (it is resting)"
                ].join("\n")
            }
        },

        // a mug with steam
        cup: {
            full: false, cols: 20, rows: 12, fps: 6,
            frame: function (n) {
                const t = n * 0.35, out = []
                for (let r = 0; r < 6; r++) {
                    const off = Math.round(Math.sin(t + r * 0.9) * 2)
                    out.push(" ".repeat(10 + off) + (r % 2 ? "(" : ")") + (r % 3 === 0 ? " )" : " "))
                }
                out.push("     .-----------.")
                out.push("     |  c[_]  . ,|]")
                out.push("     |    GLORY  |]")
                out.push("     \\           /")
                out.push("      `---------'")
                out.push("     (___________)")
                return out.join("\n")
            }
        },

        // GLORY in big letters with a light sweeping across it
        glory: {
            full: false, cols: 88, rows: 13, fps: 12,
            frame: function (n) {
                const f = {
                    G: [".###.", "#....", "#.###", "#...#", ".###."], L: ["#....", "#....", "#....", "#....", "#####"],
                    O: [".###.", "#...#", "#...#", "#...#", ".###."], R: ["####.", "#...#", "####.", "#..#.", "#...#"],
                    Y: ["#...#", ".#.#.", "..#..", "..#..", "..#.."]
                }
                const word = "GLORY", sweep = (n * 1.4) % 130 - 20
                const rows = []
                for (let y = 0; y < 5; y++) {
                    let line = ""
                    for (let ci = 0; ci < word.length; ci++) {
                        const bm = f[word[ci]][y]
                        for (let x = 0; x < 5; x++) {
                            const px = ci * 15 + x * 3, on = bm[x] === "#"
                            const d = Math.abs(px + y * 4 - sweep)
                            const ch = d < 4 ? "@" : d < 9 ? "%" : "#"
                            line += on ? ch.repeat(3) : "   "
                        }
                        line += "   "
                    }
                    const ln = line.replace(/\s+$/, "")
                    rows.push(ln, ln)                                  // two text rows per letter row: tall letters read better than squat ones
                }
                const dots = "  ".repeat(0) + ".".repeat(Math.floor(n / 3) % 5)
                return rows.join("\n") + "\n\n" + "              a desktop that does the typing" + dots
            }
        }
    })
}
