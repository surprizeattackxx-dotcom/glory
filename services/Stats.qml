pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// System numbers for the pill: CPU load/temp (/proc/stat, coretemp), GPU load/temp/VRAM
// (nvidia-smi streaming), RAM, and the weather (open-meteo, no key).
Singleton {
    id: root

    // ---- CPU / RAM ----
    property real cpu: 0            // 0..1
    property real cpuTemp: 0        // °C
    property real ram: 0            // 0..1
    property real ramUsedGb: 0
    property real ramTotalGb: 0
    property var _last: null

    // ---- history for sparklines (last 60 samples, every 2 s = 2 minutes) ----
    readonly property int histLen: 60
    property var cpuHist: []
    property var gpuHist: []
    property var downHist: []
    property var upHist: []
    function push(arr, v) { const a = arr.concat([v]); return a.length > histLen ? a.slice(a.length - histLen) : a }

    // ---- network throughput (all interfaces but lo) ----
    property real down: 0          // bytes/s
    property real up: 0
    property var _net: null
    FileView { id: netdev; path: "/proc/net/dev" }
    function fmtRate(b) {
        return b >= 1048576 ? (b / 1048576).toFixed(b >= 10485760 ? 0 : 1) + "M"
             : b >= 1024 ? Math.round(b / 1024) + "K" : Math.round(b) + "B"
    }

    FileView { id: stat; path: "/proc/stat" }
    FileView { id: meminfo; path: "/proc/meminfo" }
    property string cpuTempPath: "/sys/class/hwmon/hwmon6/temp1_input"
    FileView { id: ctemp; path: root.cpuTempPath; printErrors: false }
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do n=$(cat \"$d/name\" 2>/dev/null); case \"$n\" in coretemp|k10temp|zenpower|x86_pkg_temp) if [ -r \"$d/temp1_input\" ]; then echo \"$d/temp1_input\"; exit 0; fi;; esac; done"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) root.cpuTempPath = p } }
    }

    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            stat.reload(); meminfo.reload(); ctemp.reload(); netdev.reload()
            let rx = 0, tx = 0
            for (const ln of (netdev.text() ?? "").split("\n").slice(2)) {
                const m = ln.trim().match(/^([^:]+):\s*(.*)$/)
                if (!m || m[1] === "lo") continue
                const f = m[2].split(/\s+/).map(Number)
                rx += f[0]; tx += f[8]
            }
            const t = Date.now()
            if (root._net) {
                const dt = (t - root._net.t) / 1000
                if (dt > 0) { root.down = Math.max(0, (rx - root._net.rx) / dt); root.up = Math.max(0, (tx - root._net.tx) / dt) }
            }
            root._net = { rx: rx, tx: tx, t: t }
            root.downHist = root.push(root.downHist, root.down)
            root.upHist = root.push(root.upHist, root.up)
            const l = (stat.text() ?? "").split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
            if (l.length >= 4) {
                const idle = l[3] + (l[4] ?? 0), total = l.reduce((a, b) => a + b, 0)
                if (root._last) {
                    const dt = total - root._last.total, di = idle - root._last.idle
                    if (dt > 0) root.cpu = Math.max(0, Math.min(1, 1 - di / dt))
                }
                root._last = { total: total, idle: idle }
            }
            const m = {}
            for (const ln of (meminfo.text() ?? "").split("\n")) { const p = ln.split(/:\s+/); if (p.length === 2) m[p[0]] = parseInt(p[1]) }
            if (m.MemTotal) {
                root.ramTotalGb = m.MemTotal / 1048576
                root.ramUsedGb = (m.MemTotal - (m.MemAvailable ?? 0)) / 1048576
                root.ram = root.ramUsedGb / root.ramTotalGb
            }
            const ct = parseInt(ctemp.text() ?? "")
            if (!isNaN(ct)) root.cpuTemp = ct / 1000
            root.cpuHist = root.push(root.cpuHist, root.cpu)
            root.gpuHist = root.push(root.gpuHist, root.gpu)
        }
    }

    // ---- GPU (NVIDIA) ----
    property real gpu: 0            // 0..1
    property real gpuTemp: 0
    property real vramUsed: 0       // MiB
    property real vramTotal: 1
    readonly property real vram: vramUsed / Math.max(1, vramTotal)
    Process {
        running: true
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu",
                  "--format=csv,noheader,nounits", "--loop-ms=2000"]
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(",").map(s => parseFloat(s))
                if (p.length < 4 || p.some(isNaN)) return
                root.gpu = p[0] / 100; root.vramUsed = p[1]; root.vramTotal = p[2]; root.gpuTemp = p[3]
            }
        }
    }

    // ---- weather (Detroit) ----
    readonly property real lat: Config.s.lat
    readonly property real lon: Config.s.lon
    readonly property string place: Config.s.place
    readonly property string unit: Config.s.fahrenheit ? "°F" : "°C"
    onLatChanged: wxRefetch.restart()
    onLonChanged: wxRefetch.restart()
    readonly property bool _f: Config.s.fahrenheit
    on_FChanged: wxRefetch.restart()
    Timer { id: wxRefetch; interval: 400; onTriggered: { wx.running = false; wx.running = true } }
    property real tempF: NaN
    property real feelsF: NaN
    property real hiF: NaN
    property real loF: NaN
    property int code: -1
    property int humidity: -1
    property real wind: NaN
    readonly property string windUnit: Config.s.fahrenheit ? "mph" : "km/h"
    property var forecast: []           // [{ day, code, hi, lo }]
    property bool isDay: true
    readonly property bool hasWeather: !isNaN(tempF)

    // Nerd Font "Weather Icons" block
    function weatherGlyph(c, day) {
        if (c < 0) return "\ue312"
        if (c === 0) return day ? "\ue30d" : "\ue32b"            // clear
        if (c <= 2) return day ? "\ue302" : "\ue37e"             // partly cloudy
        if (c === 3) return "\ue312"                              // overcast
        if (c === 45 || c === 48) return "\ue313"                 // fog
        if (c >= 51 && c <= 67) return "\ue318"                   // drizzle / rain
        if (c >= 71 && c <= 77) return "\ue31a"                   // snow
        if (c >= 80 && c <= 82) return "\ue319"                   // showers
        if (c >= 85 && c <= 86) return "\ue31a"                   // snow showers
        if (c >= 95) return "\ue31d"                              // thunder
        return "\ue312"
    }
    function weatherText(c) {
        return c === 0 ? "Clear" : c <= 2 ? "Partly cloudy" : c === 3 ? "Overcast" : (c === 45 || c === 48) ? "Fog"
            : c <= 57 ? "Drizzle" : c <= 67 ? "Rain" : c <= 77 ? "Snow" : c <= 82 ? "Showers" : c <= 86 ? "Snow showers"
            : c >= 95 ? "Thunderstorm" : ""
    }
    readonly property string weatherIcon: weatherGlyph(code, isDay)

    Process {
        id: wx
        command: ["curl", "-s", "-A", "Mozilla/5.0", "--max-time", "10",
            "https://api.open-meteo.com/v1/forecast?latitude=" + root.lat + "&longitude=" + root.lon
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min&forecast_days=4&timezone=auto"
            + "&temperature_unit=" + (Config.s.fahrenheit ? "fahrenheit" : "celsius")
            + "&wind_speed_unit=" + (Config.s.fahrenheit ? "mph" : "kmh")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    root.tempF = j.current.temperature_2m
                    root.feelsF = j.current.apparent_temperature
                    root.humidity = Math.round(j.current.relative_humidity_2m ?? -1)
                    root.wind = j.current.wind_speed_10m ?? NaN
                    root.code = j.current.weather_code
                    root.isDay = j.current.is_day === 1
                    root.hiF = j.daily.temperature_2m_max[0]
                    root.loF = j.daily.temperature_2m_min[0]
                    const days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
                    const fc = []
                    const times = j.daily.time ?? []
                    for (let i = 1; i < Math.min(4, times.length); i++) {
                        const dt = new Date(times[i] + "T12:00:00")
                        fc.push({
                            day: days[dt.getDay()] ?? times[i].slice(5),
                            code: j.daily.weather_code[i] ?? 0,
                            hi: Math.round(j.daily.temperature_2m_max[i] ?? 0),
                            lo: Math.round(j.daily.temperature_2m_min[i] ?? 0)
                        })
                    }
                    root.forecast = fc
                } catch (e) { /* offline: keep the last reading */ }
            }
        }
    }
    Timer { interval: 15 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: wx.running = true }
}
