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
        title: "Focus & Breaks"
        SettingChoice { label: "Focus length"; hint: "Spotlight  focus  ·  Control Center chip  ·  SUPER+ALT+F. Silent on, breaks paused"; key: "focusMin"
            options: [{ v: 15, t: "15m" }, { v: 25, t: "25m" }, { v: 45, t: "45m" }, { v: 60, t: "1h" }, { v: 90, t: "1h30" }] }
        SettingToggle { label: "Dim the other screens"; key: "focusDim" }
        SettingChoice { label: "Break reminder"; hint: "Nonstop use; 3 min away counts as a break. Skipped while gaming or fullscreen"; key: "breakMin"
            options: [{ v: 0, t: "Off" }, { v: 45, t: "45m" }, { v: 60, t: "1h" }, { v: 90, t: "1h30" }] }
    }
}
