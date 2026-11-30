import QtQuick
import qs.core

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(2)
    signal escaped()

    SettingSection { text: "Control Center" }
    SettingToggle { label: "App volumes + output picker"; key: "mixer" }

    SettingSection { text: "Search" }
    SettingChoice { label: "Look"; hint: "Hex = app results as a honeycomb (arrows move, enter opens)"; key: "spotStyle"
        options: [{ v: "list", t: "List" }, { v: "hex", t: "Hex" }] }
    SettingChoice { label: "Web search ( ? )"; key: "searchEngine"
        options: [{ v: "duckduckgo", t: "DuckDuckGo" }, { v: "google", t: "Google" }, { v: "brave", t: "Brave" }, { v: "startpage", t: "Startpage" }] }
    SettingToggle { label: "Open windows in results"; hint: "Type an app name to jump to its window"; key: "searchWindows" }
    SettingRow {
        label: "Terminal"; hint: "Used by > commands and ! package installs"
        SettingField { text: Config.s.terminal; placeholder: "kitty"; onAccepted: Config.s.terminal = text.trim() || "kitty"; onEscaped: tab.escaped() }
    }

    SettingSection { text: "Prefixes" }
    Repeater {
        model: [["25m  1h30  1:30", "start a timer   ·   sw = stopwatch"], ["=", "math, units, currency (qalc)"], [":", "emoji, enter copies"],
                ["!", "pacman packages"], ["#", "your keybinds"], ["?", "web search"], [">", "run in a terminal"]]
        delegate: Item {
            required property var modelData
            width: tab.width; height: Theme.px(26)
            Text { x: Theme.px(10); width: Theme.px(150); text: modelData[0]; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold } }
            Text { x: Theme.px(170); text: modelData[1]; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
        }
    }
}
