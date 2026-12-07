import QtQuick
import Quickshell
import qs.core
import qs.services

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    SettingGroup {
        title: "Who answers"
        SettingChoice { label: "Desktop agent"; hint: "Who answers \"/\" in Spotlight. Either way it can only pick from GLORY's fixed actions, and you can revert within 10 s"; key: "agentBackend"
            options: [{ v: "claude", t: "Claude" }, { v: "agy", t: "Antigravity" }] }
        SettingChoice { label: "Claude model"; hint: "Used when the desktop agent is Claude"; key: "agentModel"
            options: [{ v: "sonnet", t: "Sonnet" }, { v: "opus", t: "Opus" }, { v: "haiku", t: "Haiku" }] }
        SettingChoice { label: "Antigravity model"; hint: "Used when the desktop agent is Antigravity"; key: "agyModel"
            options: [{ v: "gemini-4-carbon-low", t: "Carbon low" }, { v: "gemini-4-carbon-medium", t: "Carbon med" }, { v: "gemini-4-neon-low", t: "Neon low" }, { v: "gemini-4-hydrogen-low", t: "Hydrogen low" }] }
    }

    SettingGroup {
        title: "Status & alerts"
        SettingToggle { label: "Crash alerts"; hint: "A popup when an app crashes. Click it to have Claude read the stack trace (never the core file)"; key: "crashWatch" }
        SettingToggle { label: "Coding agents"; hint: "A chip showing Claude Code working, waiting for you, or finished, with a notice when it finishes"; key: "agentIsland" }
    }

    SettingGroup {
        title: "Ask & approvals"
        SettingChoice { label: "Ask model"; hint: "Spotlight  @ question  ·  web search on, no file or shell tools"; key: "askModel"
            options: [{ v: "haiku", t: "Haiku" }, { v: "sonnet", t: "Sonnet" }, { v: "opus", t: "Opus" }] }
        SettingToggle { label: "Approvals in the pill"; hint: "Allow / Deny for Claude Code permission prompts"; key: "approvals" }
        SettingSlide { visible: Config.s.approvals; label: "   Time to answer"; hint: "Then Claude asks in its terminal instead"; key: "approvalSeconds"; from: 10; to: 60; step: 5; fmt: v => Math.round(v) + " s" }
        SettingToggle { visible: Config.s.approvals; label: "   Even when a terminal is focused"; hint: "Off: the pill only asks while you're in another app"; key: "approveInTerminal" }
    }

    SettingGroup {
        title: "Scenes, routines & tasks"
        SettingRow { label: "Where they live"; hint: "Spotlight: / save as <name>, / every weekdays 08:00 <task>, / routines, / tasks, / bg <task>, / brief, / undo" }
        SettingRow { label: "Saved"; hint: Agent.scenes.length + " scenes  ·  " + Routines.items.length + " routines  ·  " + Confirm.history.length + " recent changes" }
    }
}
