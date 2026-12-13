.pragma library
// Small helpers shared by the ASCII scenes. A "grid" is an array of rows, each an array of single characters.

function grid(w, h, ch) { const g = []; for (let y = 0; y < h; y++) g.push(new Array(w).fill(ch)); return g }
function join(g) { return g.map(r => r.join("")).join("\n") }
function clamp(v, a, b) { return v < a ? a : v > b ? b : v }
function pick(r, arr) { return arr[Math.floor(r() * arr.length)] }

// write a string into the grid, clipped; spaces overwrite what is there
function put(g, x, y, s) {
    x = Math.floor(x); y = Math.floor(y)
    if (y < 0 || y >= g.length) return
    for (let i = 0; i < s.length; i++) { const xx = x + i; if (xx >= 0 && xx < g[y].length) g[y][xx] = s[i] }
}
// same, but spaces are see-through (for sprites drawn over a background)
function stamp(g, x, y, lines) {
    x = Math.floor(x); y = Math.floor(y)
    for (let j = 0; j < lines.length; j++) {
        const yy = y + j
        if (yy < 0 || yy >= g.length) continue
        for (let i = 0; i < lines[j].length; i++) { const xx = x + i; if (xx >= 0 && xx < g[yy].length && lines[j][i] !== " ") g[yy][xx] = lines[j][i] }
    }
}
// small seeded random so a scene can restart the same way
function rng(seed) { let s = seed >>> 0 || 1; return () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296 } }
function seedNow() { return (Date.now() % 1000003) + 1 }
