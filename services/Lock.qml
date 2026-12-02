pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.core

// Lock screen state + password check. The password is checked by PAM (pam/password: the logged-in user's unix password),
// never stored. Safeguards:
//   - a marker file survives a crash/restart of the shell, so a restart while locked locks again (never an open session)
//   - if PAM cannot start at all (no config file), the lock releases itself instead of trapping you behind a dead prompt
//   - Noctalia's `session lock` stays available on SUPER+CTRL+L as a second way in
//   - lockTest (config key, off) lets scripts try a password through IPC; with a test PAM config only
Singleton {
    id: root
    property bool locked: false
    property string typed: ""                    // what is being typed (dots on every screen)
    property string status: ""
    property bool statusIsError: false
    property bool checking: false
    property bool pendingSubmit: false
    readonly property string marker: Quickshell.env("HOME") + "/.cache/glory/locked"
    readonly property string user: Quickshell.env("USER")
    readonly property string pamConfig: (Config.s.lockPamDir !== "" ? Config.s.lockPamDir : Quickshell.shellPath("pam")) + "/" + Config.s.lockPam

    function lock() {
        if (locked) return true
        typed = ""; status = ""; checking = false; pendingSubmit = false
        if (!pam.start()) {                       // no config file: never trap the user behind a prompt that cannot work
            status = "Password check is not set up"; statusIsError = true
            Quickshell.execDetached(["rm", "-f", marker])
            return false
        }
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && : > "$1"', "sh", marker])
        locked = true
        return true
    }
    function unlocked() {
        locked = false; typed = ""; status = ""; checking = false; pendingSubmit = false
        pam.abort()
        Quickshell.execDetached(["rm", "-f", marker])
    }
    function type(t) { if (!checking) { typed += t; status = "" } }
    function backspace() { if (!checking) typed = typed.slice(0, -1) }
    function clear() { if (!checking) typed = "" }
    function submit() {
        if (!locked || checking || typed === "") return
        checking = true; status = "Checking…"; statusIsError = false
        if (pam.responseRequired) { const t = typed; typed = ""; pam.respond(t) } else pendingSubmit = true
    }

    PamContext {
        id: pam
        configDirectory: Config.s.lockPamDir !== "" ? Config.s.lockPamDir : Quickshell.shellPath("pam")
        config: Config.s.lockPam
        user: root.user
        onResponseRequiredChanged: {
            if (responseRequired && root.pendingSubmit) { root.pendingSubmit = false; const t = root.typed; root.typed = ""; respond(t) }
        }
        onCompleted: result => {
            if (result === PamResult.Success) { root.unlocked(); return }
            root.checking = false; root.typed = ""
            root.status = result === PamResult.MaxTries ? "Too many tries, wait a moment" : (result === PamResult.Error ? "Authentication error" : "Wrong password")
            root.statusIsError = true
            retry.restart()
        }
        onError: e => { root.checking = false; root.status = "Authentication error"; root.statusIsError = true; retry.restart() }
    }
    // the next attempt, after a short pause (also slows guessing down)
    Timer { id: retry; interval: 1200; onTriggered: if (root.locked) { pam.abort(); pam.start() } }

    // PAM never answered (a dead context, not a wrong password): release the lock rather than trap the user
    Timer {
        id: watchdog
        interval: 8000
        running: root.checking
        onTriggered: {
            if (!root.checking) return
            root.checking = false; root.typed = ""; root.pendingSubmit = false
            root.status = "Password check failed"; root.statusIsError = true
            root.unlocked()
        }
    }

    // lock when the machine has been idle
    IdleMonitor {
        id: idle
        enabled: Config.s.lockIdleMin > 0 && !root.locked
        timeout: Math.max(30, Config.s.lockIdleMin * 60)
        respectInhibitors: true
        onIsIdleChanged: if (isIdle && Config.s.lockIdleMin > 0 && !root.locked) root.lock()
    }

    // lock before suspend (logind PrepareForSleep), like Noctalia's lock_before_suspend
    Process {
        id: sleepWatch
        running: Config.s.lockOnSuspend
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1"]
        stdout: SplitParser {
            onRead: line => { if (line.indexOf("PrepareForSleep (true)") >= 0 && !root.locked) root.lock() }
        }
    }

    // a restart while locked: lock again straight away
    FileView {
        path: root.marker
        printErrors: false
        onLoaded: root.lock()
    }

    IpcHandler {
        target: "lock"
        function lock(): string { return root.lock() ? "locked" : root.status }
        function unlock(): void { root.unlocked() }
        function state(): string { return JSON.stringify({ locked: root.locked, checking: root.checking, status: root.status, typed: root.typed.length, idleMin: Config.s.lockIdleMin, onSuspend: Config.s.lockOnSuspend, pam: root.pamConfig }) }
        // test hook, disabled unless the lockTest config key is on (used with a throw-away PAM config only)
        function attempt(pw: string): string {
            if (!Config.s.lockTest) return "disabled"
            if (!root.locked) return "not locked"
            root.typed = pw; root.submit(); return "sent"
        }
    }
}
