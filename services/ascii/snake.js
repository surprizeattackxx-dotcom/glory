.pragma library
.import "h.js" as H
// a snake that plays itself (breadth-first to the food)
function make() {
    const W = 34, Ht = 14, DIRS = [[1, 0], [0, 1], [-1, 0], [0, -1]]
    let s = null, food = null, r = null, pause = 0, score = 0
    const key = (x, y) => y * W + x
    function placeFood() {
        const used = new Set(s.map(p => key(p.x, p.y)))
        let k = 0
        do { k = Math.floor(r() * W * Ht) } while (used.has(k))
        food = { x: k % W, y: Math.floor(k / W) }
    }
    function init() {
        r = H.rng(H.seedNow())
        s = [{ x: 6, y: 7 }, { x: 5, y: 7 }, { x: 4, y: 7 }]; score = 0; pause = 0
        placeFood()
    }
    function nextCell() {
        const head = s[0], hk = key(head.x, head.y), fk = key(food.x, food.y)
        const blocked = new Set(s.slice(0, -1).map(p => key(p.x, p.y)))
        const prev = new Map([[hk, -1]]), q = [hk]
        let found = false
        while (q.length) {
            const k = q.shift()
            if (k === fk) { found = true; break }
            const x = k % W, y = Math.floor(k / W)
            for (const d of DIRS) {
                const nx = x + d[0], ny = y + d[1]
                if (nx < 0 || ny < 0 || nx >= W || ny >= Ht) continue
                const nk = key(nx, ny)
                if (prev.has(nk) || blocked.has(nk)) continue
                prev.set(nk, k); q.push(nk)
            }
        }
        if (found) {
            let k = fk
            while (prev.get(k) !== hk) k = prev.get(k)
            return { x: k % W, y: Math.floor(k / W) }
        }
        const free = DIRS.map(d => ({ x: head.x + d[0], y: head.y + d[1] })).filter(p => p.x >= 0 && p.y >= 0 && p.x < W && p.y < Ht && !blocked.has(key(p.x, p.y)))
        return free.length ? free[Math.floor(r() * free.length)] : null
    }
    return {
        full: false, cols: W * 2 + 2, rows: Ht + 2, fps: 12, init: init,
        frame: function (n) {
            if (!s) init()
            if (pause > 0) { if (--pause === 0) init() }
            else {
                const nx = nextCell()
                if (!nx) pause = 24
                else {
                    s.unshift(nx)
                    if (nx.x === food.x && nx.y === food.y) { score++; placeFood() } else s.pop()
                    if (s.length > W * Ht * 0.5) pause = 24
                }
            }
            const g = H.grid(W * 2 + 2, Ht + 2, " ")
            const title = "+- snake " + score + " " + (pause ? "(game over) " : "")
            for (let x = 0; x < W * 2 + 2; x++) { g[0][x] = x < title.length ? title[x] : "-"; g[Ht + 1][x] = "-" }
            g[0][0] = g[0][W * 2 + 1] = g[Ht + 1][0] = g[Ht + 1][W * 2 + 1] = "+"
            for (let y = 1; y <= Ht; y++) { g[y][0] = "|"; g[y][W * 2 + 1] = "|" }
            H.put(g, 1 + food.x * 2, 1 + food.y, "()")
            for (let i = s.length - 1; i >= 0; i--) H.put(g, 1 + s[i].x * 2, 1 + s[i].y, i === 0 ? (pause ? "xx" : "@@") : "##")
            return H.join(g)
        }
    }
}
