.pragma library
// GLORY in big letters with a light sweeping across it
function make() {
    const F = {
        G: [".###.", "#....", "#.###", "#...#", ".###."], L: ["#....", "#....", "#....", "#....", "#####"],
        O: [".###.", "#...#", "#...#", "#...#", ".###."], R: ["####.", "#...#", "####.", "#..#.", "#...#"],
        Y: ["#...#", ".#.#.", "..#..", "..#..", "..#.."]
    }
    const word = "GLORY"
    return {
        full: false, cols: 87, rows: 12, fps: 12,
        frame: function (n) {
            const sweep = (n * 1.4) % 130 - 20, rows = []
            for (let y = 0; y < 5; y++) {
                let line = ""
                for (let ci = 0; ci < word.length; ci++) {
                    const bm = F[word[ci]][y]
                    for (let x = 0; x < 5; x++) {
                        const d = Math.abs(ci * 15 + x * 3 + y * 4 - sweep)
                        line += bm[x] === "#" ? (d < 4 ? "@" : d < 9 ? "%" : "#").repeat(3) : "   "
                    }
                    line += "   "
                }
                const ln = line.replace(/\s+$/, "")
                rows.push(ln, ln)                      // two text rows per letter row: tall letters read better than squat ones
            }
            return rows.join("\n") + "\n\n              a desktop that does the typing" + ".".repeat(Math.floor(n / 3) % 5)
        }
    }
}
