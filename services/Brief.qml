pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.core

// Day brief: gathers what GLORY already knows (calendar, weather, unread notifications, background tasks and routines, recent crashes) into
// plain facts and asks Claude to turn it into a short briefing in the Ask panel. You trigger it (Spotlight "/ brief", IPC `brief now`), so nothing
// is sent unprompted. Notifications go as app + title only (never the body); the full text sent is the first turn of the chat, so you can read it.
Singleton {
    id: root

    function hm(t) { return Qt.formatTime(new Date(t), "h:mm ap") }
    function facts() {
        const out = [], now = Date.now()
        const d0 = new Date(); d0.setHours(0, 0, 0, 0)
        const eod = d0.getTime() + 86400000, eod2 = eod + 86400000
        out.push("Now: " + Qt.formatDateTime(new Date(), "dddd MMMM d, h:mm ap"))

        const ev = (day0, day1) => Cal.events.filter(e => e.end > Math.max(now, day0) && e.start < day1)
        const fmt = e => e.allDay ? "all day: " + e.title : hm(e.start) + "-" + hm(e.end) + " " + e.title + (e.loc ? " @ " + e.loc : "")
        const today = ev(d0.getTime(), eod), tmrw = ev(eod, eod2)
        out.push("Calendar today (remaining): " + (today.length ? today.map(fmt).join("; ") : "nothing"))
        out.push("Calendar tomorrow: " + (tmrw.length ? tmrw.slice(0, 6).map(fmt).join("; ") : "nothing"))

        if (Stats.hasWeather) out.push("Weather: " + Math.round(Stats.tempF) + "°F now (feels " + Math.round(Stats.feelsF) + "), high " + Math.round(Stats.hiF) + ", low " + Math.round(Stats.loF) +
                                       ", wind " + Math.round(Stats.wind) + " " + Stats.windUnit + ", humidity " + Stats.humidity + "% (weather code " + Stats.code + ", WMO)")

        const un = Notifs.history.filter(n => !n.read)
        const by = {}; un.forEach(n => { by[n.app] = (by[n.app] || 0) + 1 })
        out.push("Unread notifications: " + (un.length ? un.length + " (" + Object.keys(by).map(a => a + " " + by[a]).join(", ") + "). Latest titles: " +
                 un.slice(0, 8).map(n => n.app + ": " + (n.title || "").slice(0, 60)).join("; ") : "none"))

        const rs = Routines.items.map(r => r.task.slice(0, 50) + " [" + Routines.status(r) + "]")
        if (rs.length) out.push("Routines: " + rs.join("; "))
        if (Agent.bgBusy || Agent.bgQueue.length) out.push("Background tasks: running \"" + Agent.bgTask + "\", " + Agent.bgQueue.length + " queued")
        const cr = Crash.items.filter(c => now - Number(c.ts) / 1000 < 86400000)
        out.push("Crashes in the last 24 h: " + (cr.length ? cr.map(c => c.name + " " + c.sig + " " + Crash.ago(c.ts)).join("; ") : "none"))
        if (Usage.loaded) out.push("Claude Code usage today: " + Usage.line(Usage.data.today || {}))
        return out.join("\n")
    }

    function now() {
        const prompt = "Give me my day brief from the facts below. Lead with the one or two things that need my attention (a meeting soon, a crash, a failed routine), " +
                       "then the day in order. Weather in one short line with what to wear or bring only if it matters. Skip any section that is empty. " +
                       "Use only these facts, invent nothing, no greeting, under 150 words.\n\n" + facts()
        Ask.reset(); Ask.ask(prompt)
        Desk.pillScreen = Hyprland.focusedMonitor?.name ?? Desk.pillScreen
        Desk.pillState = "ask"
    }

    IpcHandler {
        target: "brief"
        function now(): void { root.now() }
        function facts(): string { return root.facts() }
    }
}
