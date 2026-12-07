import QtQuick
import qs.core
import qs.services

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    SettingGroup {
        title: "Timers"
        SettingToggle { label: "Chime when a timer ends"; key: "timerSound" }
        SettingRow {
            label: "Running"; hint: Timers.items.length ? Timers.items.map(it => it.label + " " + Timers.text(it)).join("   ·   ") : "none"
            SettingBtn { visible: Timers.items.length > 0; label: "Clear all"; tint: Theme.error; onClicked: Timers.items = [] }
        }
    }

    SettingGroup {
        title: "Calendar"
        SettingChoice { label: "Source"; hint: Cal.viaNoctalia ? (Cal.noctaliaOk ? "Noctalia's calendar: " + Cal.events.length + " events. Its reminders show in the notification island" : (Cal.error || "waiting…")) : "A feed link (Google: secret address in iCal format)"; key: "calSource"
            options: [{ v: "noctalia", t: "Noctalia" }, { v: "ical", t: "iCal link" }] }
        SettingRow {
            visible: !Cal.viaNoctalia
            label: Cal.sources.length > 1 ? "Add another calendar" : "iCal link"
            hint: Cal.hasSource ? (Cal.error ? Cal.error : Cal.sources.length + (Cal.sources.length === 1 ? " calendar, " : " calendars, ") + Cal.events.length + " events loaded. Paste another link and press Enter to add it") : "Google Calendar → Settings → your calendar → Secret address in iCal format"
            SettingField {
                id: icsF
                width: Theme.px(260)
                placeholder: "paste the link, enter"
                onAccepted: { const t = text.trim(); if (t && Cal.sources.indexOf(t) < 0) Config.s.calIcs = Cal.sources.concat([t]).join(" "); text = ""; Cal.refresh() }
                onEscaped: tab.escaped()
            }
        }
        Repeater { model: Cal.viaNoctalia ? [] : Cal.feeds; delegate: SettingCalendar {} }
        SettingBtn { visible: !Cal.viaNoctalia && Cal.hasSource; label: Cal.sources.length > 1 ? "Remove all calendars" : "Remove the calendar"; tint: Theme.error; onClicked: { Config.s.calIcs = "" } }
        SettingChoice { visible: !Cal.viaNoctalia; label: "Remind me"; hint: "A pill reminder before an event starts"; key: "calRemindMin"
            options: [{ v: 0, t: "Off" }, { v: 5, t: "5m" }, { v: 10, t: "10m" }, { v: 15, t: "15m" }, { v: 30, t: "30m" }] }
        SettingToggle { label: "Week starts on Monday"; key: "weekMon" }
    }

    SettingGroup {
        title: "Focus & Breaks"
        SettingChoice { label: "Focus length"; hint: "Spotlight  focus  ·  Control Center chip  ·  SUPER+ALT+F. Silent on, breaks paused"; key: "focusMin"
            options: [{ v: 15, t: "15m" }, { v: 25, t: "25m" }, { v: 45, t: "45m" }, { v: 60, t: "1h" }, { v: 90, t: "1h30" }] }
        SettingToggle { label: "Dim the other screens"; key: "focusDim" }
        SettingChoice { label: "Break reminder"; hint: "Nonstop use; 3 min away counts as a break. Skipped while gaming or fullscreen"; key: "breakMin"
            options: [{ v: 0, t: "Off" }, { v: 45, t: "45m" }, { v: 60, t: "1h" }, { v: 90, t: "1h30" }] }
    }

    SettingGroup {
        title: "Claude"
        SettingChoice { label: "Ask model"; hint: "Spotlight  @ question  ·  web search on, no file or shell tools"; key: "askModel"
            options: [{ v: "haiku", t: "Haiku" }, { v: "sonnet", t: "Sonnet" }, { v: "opus", t: "Opus" }] }
        SettingToggle { label: "Approvals in the pill"; hint: "Allow / Deny for Claude Code permission prompts"; key: "approvals" }
        SettingSlide { visible: Config.s.approvals; label: "   Time to answer"; hint: "Then Claude asks in its terminal instead"; key: "approvalSeconds"; from: 10; to: 60; step: 5; fmt: v => Math.round(v) + " s" }
        SettingToggle { visible: Config.s.approvals; label: "   Even when a terminal is focused"; hint: "Off: the pill only asks while you're in another app"; key: "approveInTerminal" }
    }
}
