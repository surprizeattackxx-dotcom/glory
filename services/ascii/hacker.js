.pragma library
.import "h.js" as H
// a terminal scrolling logs nobody will read
function make() {
    const W = 108, Ht = 34
    const VERB = ["probe", "mount", "verify", "sync", "handshake", "flush", "resolve", "bind", "load", "scan", "negotiate", "cache"]
    const NOUN = ["kernel", "socket", "daemon", "buffer", "route", "volume", "token", "shader", "glory", "pipeline", "overlay", "scheduler"]
    let lines = null, r = null, bar = -1
    const hex = n => Array.from({ length: n }, () => Math.floor(r() * 16).toString(16)).join("")
    function mk() {
        if (bar >= 0) {
            bar += 4 + Math.floor(r() * 9)
            if (bar >= 100) { bar = -1; return "[ ########################################  ] 100%  done" }
            const f = Math.floor(bar * 0.4)
            return "[ " + "#".repeat(f) + ".".repeat(40 - f) + "  ] " + String(bar).padStart(3) + "%"
        }
        const k = r()
        if (k < 0.025) { bar = 0; return "fetching " + H.pick(r, NOUN) + "-" + hex(4) + ".pkg" }
        if (k < 0.2) return "0x" + hex(8) + "  " + Array.from({ length: 8 }, () => hex(4)).join(" ")
        const st = r() < 0.82 ? "[ OK ]" : r() < 0.7 ? "[ .. ]" : "[WARN]"
        return hex(6) + "  " + H.pick(r, VERB) + " " + H.pick(r, NOUN) + String(Math.floor(r() * 64)) + "  " + ".".repeat(4 + Math.floor(r() * 18)) + " " + st
    }
    function init() { r = H.rng(H.seedNow()); bar = -1; lines = Array.from({ length: Ht }, mk) }
    return {
        full: true, cols: W, rows: Ht, fps: 14, init: init,
        frame: function (n) {
            if (!lines) init()
            if (bar >= 0 || r() < 0.75) { lines.push(mk()); lines.shift() }
            const cur = n % 10 < 5 ? "_" : " "
            return lines.map((l, i) => i === Ht - 1 ? l + cur : l).join("\n")
        }
    }
}
