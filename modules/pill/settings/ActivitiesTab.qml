import QtQuick
import qs.core
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: Theme.px(2)

    SettingSection { text: "Timers" }
    SettingToggle { label: "Chime when a timer ends"; key: "timerSound" }
    SettingRow {
        label: "Running"; hint: Timers.items.length ? Timers.items.map(it => it.label + " " + Timers.text(it)).join("   ·   ") : "none"
        SettingBtn { visible: Timers.items.length > 0; label: "Clear all"; tint: Theme.error; onClicked: Timers.items = [] }
    }

    SettingSection { text: "Calendar" }
    SettingChoice { label: "Source"; hint: Cal.viaNoctalia ? (Cal.noctaliaOk ? "Noctalia's calendar: " + Cal.events.length + " events. Its reminders show in the notification island" : (Cal.error || "waiting…")) : "A feed link (Google: secret address in iCal format)"; key: "calSource"
        options: [{ v: "noctalia", t: "Noctalia" }, { v: "ical", t: "iCal link" }] }
    SettingRow {
        visible: !Cal.viaNoctalia
        label: "iCal link"
        hint: Cal.hasSource ? (Cal.error ? Cal.error : Cal.events.length + " events loaded") : "Google Calendar → Settings → your calendar → Secret address in iCal format"
        SettingField {
            id: icsF
            width: Theme.px(260)
            placeholder: "paste the link, enter"
            onAccepted: { Config.s.calIcs = text.trim(); text = ""; Cal.refresh() }
        }
    }
    SettingBtn { visible: !Cal.viaNoctalia && Cal.hasSource; label: "Remove the calendar"; tint: Theme.error; onClicked: { Config.s.calIcs = "" } }
    SettingChoice { visible: !Cal.viaNoctalia; label: "Remind me"; hint: "A pill reminder before an event starts"; key: "calRemindMin"
        options: [{ v: 0, t: "Off" }, { v: 5, t: "5m" }, { v: 10, t: "10m" }, { v: 15, t: "15m" }, { v: 30, t: "30m" }] }
    SettingToggle { label: "Week starts on Monday"; key: "weekMon" }

    SettingSection { text: "Focus" }
    SettingChoice { label: "Session length"; hint: "Spotlight  focus  ·  Control Center chip  ·  SUPER+ALT+F. Silent on, breaks paused"; key: "focusMin"
        options: [{ v: 15, t: "15m" }, { v: 25, t: "25m" }, { v: 45, t: "45m" }, { v: 60, t: "1h" }, { v: 90, t: "1h30" }] }
    SettingToggle { label: "Dim the other screens"; key: "focusDim" }

    SettingSection { text: "Breaks" }
    SettingChoice { label: "Remind me after"; hint: "Nonstop use; 3 min away counts as a break. Skipped while gaming or fullscreen"; key: "breakMin"
        options: [{ v: 0, t: "Off" }, { v: 45, t: "45m" }, { v: 60, t: "1h" }, { v: 90, t: "1h30" }] }

    SettingSection { text: "Ask Claude" }
    SettingChoice { label: "Model"; hint: "Spotlight  @ question  ·  web search on, no file or shell tools"; key: "askModel"
        options: [{ v: "haiku", t: "Haiku" }, { v: "sonnet", t: "Sonnet" }, { v: "opus", t: "Opus" }] }

    SettingSection { text: "Claude Code approvals" }
    SettingToggle { label: "Ask in the pill"; hint: "Allow / Deny for Claude Code permission prompts"; key: "approvals" }
    SettingSlide { visible: Config.s.approvals; label: "Time to answer"; hint: "Then Claude asks in its terminal instead"; key: "approvalSeconds"; from: 10; to: 60; step: 5; fmt: v => Math.round(v) + " s" }
    SettingToggle { visible: Config.s.approvals; label: "Even when a terminal is focused"; hint: "Off: the pill only asks while you're in another app"; key: "approveInTerminal" }
}
