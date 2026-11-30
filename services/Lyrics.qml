pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Synced lyrics from lrclib.net (free, no key), cached in memory per track.
// `line` is the current line, `prev`/`next` the neighbours; all empty when nothing is found.
Singleton {
    id: root
    property var lines: []                 // [{ t: seconds, text: "..." }]
    property string status: "idle"         // idle | loading | ready | none
    readonly property real pos: Media.position
    readonly property int index: {
        const L = lines
        if (!L.length) return -1
        let lo = 0, hi = L.length - 1, ans = -1
        while (lo <= hi) { const mid = (lo + hi) >> 1; if (L[mid].t <= pos + 0.15) { ans = mid; lo = mid + 1 } else hi = mid - 1 }
        return ans
    }
    readonly property string line: index >= 0 ? lines[index].text : ""
    readonly property string prev: index > 0 ? lines[index - 1].text : ""
    readonly property string next: index + 1 < lines.length && index + 1 >= 0 ? lines[index + 1].text : ""

    property string key: ""
    readonly property string want: Media.title ? Media.artist + "|" + Media.title : ""
    onWantChanged: {
        lines = []
        if (!want) { status = "idle"; return }
        key = want
        status = "loading"
        fetch.running = false
        fetch.command = ["curl", "-sfL", "--max-time", "8", "-G", "https://lrclib.net/api/get",
            "--data-urlencode", "artist_name=" + Media.artist,
            "--data-urlencode", "track_name=" + Media.title,
            "--data-urlencode", "duration=" + Math.round(Media.length)]
        fetch.running = true
    }

    function parse(lrc) {
        const out = []
        for (const raw of lrc.split("\n")) {
            const m = raw.match(/^\[(\d+):(\d+(?:\.\d+)?)\](.*)$/)
            if (m) out.push({ t: parseInt(m[1]) * 60 + parseFloat(m[2]), text: m[3].trim() })
        }
        return out.sort((a, b) => a.t - b.t)
    }

    Process {
        id: fetch
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    const l = j.syncedLyrics ? root.parse(j.syncedLyrics) : []
                    root.lines = l
                    root.status = l.length ? "ready" : "none"
                } catch (e) { root.lines = []; root.status = "none" }
            }
        }
    }
}
