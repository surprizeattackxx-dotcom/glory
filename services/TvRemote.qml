pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// TV remote over ADB (ported from noctalia-kde tv-remote plugin):
// power (wake/sleep), volume + mute, HDMI inputs 1..3, and navigation keys.
Singleton {
    id: root

    property bool known: false
    property bool reachable: false
    property bool awake: false
    property int volume: 0
    property int volumeMax: 100
    property int hdmi: 0            // 1..3 when on HDMI, 0 otherwise
    property bool hdmiOn: false
    property string app: ""
    property bool busy: false

    readonly property string adb: {
        const p = Config.s.tvAdb || "~/.local/opt/platform-tools-dl/platform-tools/adb"
        return p.startsWith("~/") ? Quickshell.env("HOME") + p.slice(1) : p
    }
    readonly property string addr: Config.s.tvAddr || "192.168.1.103:5555"

    readonly property string _statusCmd:
        "dumpsys power | grep -m1 mWakefulness=; " +
        "cmd media_session volume --stream 3 --get 2>&1 | tail -1; " +
        "getprop sys.vt.input.switch_source_id; " +
        "dumpsys activity activities | grep -m1 mResumedActivity"

    property int _fastTicks: 0

    Process {
        id: statusP
        command: ["sh", "-c",
            "timeout 5 \"" + root.adb + "\" connect \"" + root.addr + "\" >/dev/null 2>&1 && " +
            "timeout 6 \"" + root.adb + "\" -s \"" + root.addr + "\" shell '" + root._statusCmd + "'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.known = true
                const out = text.trim()
                root.reachable = out !== "" && !out.includes("error:") && !out.includes("offline")
                if (!root.reachable) return
                const wake = out.match(/mWakefulness=(\w+)/)
                if (wake) root.awake = wake[1] === "Awake"
                const vol = out.match(/volume is (\d+)/)
                if (vol) root.volume = parseInt(vol[1])
                const vmax = out.match(/\.\.(\d+)\]/)
                if (vmax) root.volumeMax = Math.max(1, parseInt(vmax[1]))
                const hw = out.match(/HdmiTvInputService\/HW(\d)/)
                const n = hw ? (parseInt(hw[1]) - 1) : 0
                root.hdmi = (n >= 1 && n <= 3) ? n : 0
                const act = out.match(/mResumedActivity:\s*ActivityRecord\{\S+\s+u0\s+([^\s}]+)/)
                root.app = act ? act[1] : ""
                root.hdmiOn = root.app.includes("LiveTVMainActivity")
            }
        }
    }

    Process {
        id: actP
        property string shellCmd: ""
        command: ["sh", "-c",
            "timeout 5 \"" + root.adb + "\" connect \"" + root.addr + "\" >/dev/null 2>&1 && " +
            "timeout 6 \"" + root.adb + "\" -s \"" + root.addr + "\" shell " + actP.shellCmd
        ]
        onExited: {
            root.busy = false
            root._fastTicks = 3
            fastPoll.restart()
            root.refresh()
        }
    }

    // Slow poll in background if chip visible; faster while TV panel is open or after an action
    Timer {
        interval: Desk.pillState === "tv" ? 3000 : 60000
        running: Config.s.showTv || Desk.pillState === "tv"
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Timer {
        id: fastPoll
        interval: 1500
        repeat: true
        onTriggered: {
            if (--root._fastTicks <= 0) stop()
            root.refresh()
        }
    }

    function refresh() {
        if (!statusP.running) statusP.running = true
    }

    function _exec(shCmd) {
        if (actP.running) return
        busy = true
        actP.shellCmd = shCmd
        actP.running = true
    }

    function key(code) { _exec("'input keyevent " + parseInt(code) + "'") }
    function wake() { key(224) }
    function sleep() { key(223) }
    function togglePower() { if (awake) sleep(); else wake() }
    function volUp() { key(24) }
    function volDown() { key(25) }
    function mute() { key(164) }
    function setVolume(n) {
        const v = Math.max(0, Math.min(volumeMax, Math.round(n)))
        volume = v
        _exec("'cmd media_session volume --stream 3 --set " + v + "'")
    }
    function input(hdmiNum) {
        const hw = Math.max(1, Math.min(3, parseInt(hdmiNum))) + 1
        const uri = "content://android.media.tv/passthrough/com.vt.source.external%2F.hdmi.HdmiTvInputService%2FHW" + hw
        _exec("'am start -a android.intent.action.VIEW -d \"" + uri + "\"'")
    }

    IpcHandler {
        target: "tv"
        function state(): string {
            return JSON.stringify({
                known: root.known, reachable: root.reachable, awake: root.awake,
                volume: root.volume, volumeMax: root.volumeMax, hdmi: root.hdmi,
                hdmiOn: root.hdmiOn, app: root.app, busy: root.busy
            })
        }
        function refresh(): void { root.refresh() }
        function wake(): void { root.wake() }
        function sleep(): void { root.sleep() }
        function toggle(): void { root.togglePower() }
        function volUp(): void { root.volUp() }
        function volDown(): void { root.volDown() }
        function mute(): void { root.mute() }
        function input(n: int): void { root.input(n) }
        function key(code: int): void { root.key(code) }
    }
}
