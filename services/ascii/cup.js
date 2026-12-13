.pragma library
// a mug with steam
function make() {
    return {
        full: false, cols: 20, rows: 12, fps: 6,
        frame: function (n) {
            const t = n * 0.35, out = []
            for (let r = 0; r < 6; r++) {
                const off = Math.round(Math.sin(t + r * 0.9) * 2)
                out.push(" ".repeat(10 + off) + (r % 2 ? "(" : ")") + (r % 3 === 0 ? " )" : " "))
            }
            out.push("     .-----------.", "     |  c[_]  . ,|]", "     |    GLORY  |]", "     \\           /", "      `---------'", "     (___________)")
            return out.join("\n")
        }
    }
}
