.pragma library
// a cat that naps, blinks and swishes its tail
function make() {
    return {
        full: false, cols: 30, rows: 10, fps: 3,
        frame: function (n) {
            const blink = (n % 14) === 6 || (n % 14) === 7
            const eyes = blink ? "-.-" : "o.o"
            const tail = ["~", "~", "-", "_", "-", "~"][n % 6]
            const z = ["", " z", " zZ", " zZz", " Z z", "  Z"][Math.floor(n / 2) % 6]
            const ears = (n % 23) === 11 ? "  /|_/|" : "  /\\_/\\"
            return [z, "", "       " + ears, "      ( " + eyes + " )", "       > ^ <", "      /|   |\\", "     (_|___|_)" + tail + tail, "      ~~~~~~~", "", "  a good cat. (it is resting)"].join("\n")
        }
    }
}
