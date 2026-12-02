import QtQuick
import qs.core

Column {
    width: parent ? parent.width : 0
    spacing: Theme.px(2)

    SettingSection { text: "Size" }
    SettingSlide { label: "Interface scale"; hint: "Size of everything GLORY draws"; key: "uiScale"; from: 1.0; to: 2.4; step: 0.1; fmt: v => v.toFixed(1) + "×" }

    SettingSection { text: "Motion" }
    SettingToggle { label: "Lively Control Center"; hint: "Springy presses, bead sliders and tiles rising in; same colours as before"; key: "ccLively" }
    SettingToggle { label: "Liquid Control Center"; hint: "Floating glass cards with edge light and springy tiles, instead of a solid panel"; key: "ccLiquid" }
    SettingChoice {
        label: "Pause for games"
        hint: Desk.gameMode ? "Paused now" + ((Desk.gameApp || Desk.standaloneGameApp) ? "  ·  " + (Desk.gameApp || Desk.standaloneGameApp) : "")
            : (Desk.noctaliaGame ? "Noctalia sees " + Desk.gameApp + ", not focused" : Desk.hasNoctalia ? "Follows Noctalia's game mode" : "Detects Steam/gamescope windows")
        key: "gamePause"
        options: [{ v: "focused", t: "Game focused" }, { v: "noctalia", t: "Any game open" }, { v: "off", t: "Never" }]
    }
    SettingChoice { label: "Animations"; hint: "Game mode turns them off by itself"; key: "motion"
        options: [{ v: 1.0, t: "Full" }, { v: 0.5, t: "Calm" }, { v: 0, t: "Off" }] }
    SettingChoice { label: "Colours"; hint: "Noctalia = same palette as the rest of the desktop"; key: "colorSource"
        options: [{ v: "noctalia", t: "Noctalia" }, { v: "wallpaper", t: "Wallpaper" }] }
    SettingChoice { label: "Window motion"; hint: "Hyprland open / close / workspace animations. Yours = hyprland.lua"; key: "winMotion"
        options: [{ v: "yours", t: "Yours" }, { v: "glory", t: "Glory" }, { v: "snappy", t: "Snappy" }, { v: "calm", t: "Calm" }, { v: "bouncy", t: "Bouncy" }] }
    SettingChoice { label: "Skin"; hint: "The whole pill's look; colours still come from Noctalia"; key: "skin"
        options: [{ v: "chill", t: "Chill" }, { v: "liquid", t: "Liquid" }, { v: "glass", t: "Glass" }, { v: "neon", t: "Neon" }, { v: "block", t: "Block" }] }
    SettingToggle { label: "Edge light"; hint: "Prism rim on windows and the pill; the light follows your cursor"; key: "edgeLight" }
    SettingToggle { label: "Spotlight rises"; hint: "Lifts off the edge to the middle of the screen"; key: "spotRise" }
    SettingChoice { label: "Volume OSD"; hint: "Dial = glass knob in the middle of the screen"; key: "osdStyle"
        options: [{ v: "dial", t: "Dial" }, { v: "pill", t: "Pill" }] }
    SettingToggle { label: "Hover peek"; hint: "Hover the centre pill for a stats marquee"; key: "hoverPeek" }
    SettingChoice { label: "Screen frame"; hint: "A band around the screen, hanging off Noctalia's bar"; key: "frame"
        options: [{ v: "work", t: "Work" }, { v: "all", t: "All" }, { v: "off", t: "Off" }] }
    SettingSlide { visible: Config.s.frame !== "off"; label: "Frame width"; key: "frameWidth"; from: 3; to: 14; step: 1; fmt: v => Math.round(v) + "" }
    SettingToggle { label: "Wavy progress"; hint: "Song and timer rings wiggle; the song one moves with the bass"; key: "wavy" }
    SettingToggle { label: "Liquid morph"; hint: "The pill squashes and springs back when it changes shape"; key: "liquid" }
    SettingToggle { label: "Lean toward the cursor"; hint: "Hovering makes the pill lean and swell a little"; key: "lean" }

    SettingSection { text: "Lock screen" }
    SettingToggle { label: "Lock before sleep"; hint: "The screen locks when the machine suspends or closes the lid"; key: "lockOnSuspend" }
    SettingSlide { label: "Lock when idle"; hint: "Counts only when nothing holds the screen awake (music or video does)"; key: "lockIdleMin"; from: 0; to: 60; step: 1; fmt: v => v < 1 ? "Off" : Math.round(v) + " min" }
}
