import QtQuick
import qs.core

Column {
    width: parent ? parent.width : 0
    spacing: Theme.px(2)
    signal openPicker()

    SettingSection { text: "Transition" }
    SettingToggle { label: "Outline transition"; hint: "Trace the character first, then fill in. Off = plain fade"; key: "outline" }
    SettingSlide { visible: Config.s.outline; label: "Wait for a new cut-out"; hint: "Uncached wallpapers take ~7 s on the CPU"; key: "outlineWait"; from: 0; to: 20; step: 1; fmt: v => Math.round(v) + " s" }
    SettingToggle { visible: Config.s.outline; label: "Pre-cut the folder in the background"; hint: "Low priority, every 30 minutes"; key: "outlineWarm" }

    SettingSection { text: "Behind the character" }
    SettingChoice { label: "Depth clock"; hint: "A big clock the character stands in front of"; key: "depthClock"
        options: [{ v: "tv", t: "TV" }, { v: "all", t: "All" }, { v: "off", t: "Off" }] }
    SettingChoice { label: "Ambient"; hint: "Auto follows the weather in " + Config.s.place; key: "ambient"
        options: [{ v: "auto", t: "Auto" }, { v: "snow", t: "Snow" }, { v: "rain", t: "Rain" }, { v: "dust", t: "Dust" }, { v: "off", t: "Off" }] }
    SettingToggle { label: "Rim glow"; hint: "A soft glow around the character"; key: "rimGlow" }
    SettingToggle { label: "Bass pulse"; hint: "The background breathes with the music"; key: "wallPulse" }
    SettingToggle { label: "Focus blur"; hint: "Blur and dim the wallpaper while windows are open"; key: "focusBlur" }
    SettingToggle { label: "TV now playing"; hint: "Big cover and lyrics on the TV while music plays"; key: "tvNowPlaying" }

    SettingSection { text: "Rotation" }
    SettingChoice { label: "New wallpaper every"; hint: "Random pick from the library, paused in game mode"; key: "rotateMin"
        options: [{ v: 0, t: "Off" }, { v: 30, t: "30m" }, { v: 60, t: "1h" }, { v: 180, t: "3h" }] }
    SettingToggle { label: "Daily Wallhaven"; hint: "One fresh top 4K pick each morning"; key: "dailyWallhaven" }

    SettingSection { text: "Picker" }
    SettingToggle { label: "Preview on the real screens"; hint: "Off: browsing only previews on the picker's monitor map"; key: "livePreview" }
    SettingRow { label: "Open the wallpaper picker"; hint: "SUPER + W"
        SettingBtn { label: "Open"; onClicked: openPicker() } }
}
