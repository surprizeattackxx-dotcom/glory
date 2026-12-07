import QtQuick
import qs.core
import qs.services

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    SettingGroup {
        title: "Appearance & Scale"
        SettingSlide { label: "Interface scale"; hint: "Size of everything GLORY draws"; key: "uiScale"; from: 1.0; to: 2.4; step: 0.1; fmt: v => v.toFixed(1) + "×" }
        SettingChoice { label: "Skin"; hint: "The whole pill's look; colours still come from your active palette"; key: "skin"
            options: [
                { v: "chill", t: "Chill" }, { v: "prism", t: "Prism" }, { v: "holo", t: "Holo" },
                { v: "frost", t: "Frost" }, { v: "vapor", t: "Vapor" }, { v: "crt", t: "CRT" },
                { v: "obsidian", t: "Obsidian" }, { v: "liquid", t: "Liquid" }, { v: "glass", t: "Glass" },
                { v: "neon", t: "Neon" }, { v: "block", t: "Block" }
            ] }
        SettingToggle { label: "Edge light"; hint: "Prism rim on windows and the pill; the light follows your cursor"; key: "edgeLight" }
        SettingChoice { label: "Window motion"; hint: "Hyprland open / close / workspace animations. Yours = hyprland.lua"; key: "winMotion"
            options: [{ v: "yours", t: "Yours" }, { v: "glory", t: "Glory" }, { v: "snappy", t: "Snappy" }, { v: "calm", t: "Calm" }, { v: "bouncy", t: "Bouncy" }] }
    }

    SettingGroup {
        title: "Colour & Palettes"
        SettingChoice { label: "Colours"; hint: "Palette = pick a colour scheme below · Wallpaper = match your wallpaper"; key: "colorSource"
            options: [{ v: "noctalia", t: "Palette" }, { v: "wallpaper", t: "Wallpaper" }] }
        SettingRow {
            visible: Config.s.colorSource !== "wallpaper"
            label: "Active palette"; hint: ThemeSync.palettes.length + " schemes · click a swatch to switch"
            Row {
                spacing: Theme.px(6)
                SettingField {
                    id: palFilter
                    width: Theme.px(150)
                    placeholder: "Filter palettes…"
                    onEscaped: tab.escaped()
                }
                SettingBtn {
                    visible: Wall.current?.kind === "image"
                    label: "From Wall"
                    onClicked: ThemeSync.extractFromWallpaper(Wall.current?.path ?? "")
                }
            }
        }
        Flickable {
            visible: Config.s.colorSource !== "wallpaper"
            width: parent.width
            height: Theme.px(196)
            contentHeight: palGrid.implicitHeight + Theme.px(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Grid {
                id: palGrid
                x: Theme.px(4); y: Theme.px(4)
                width: parent.width - Theme.px(8)
                columns: 3
                columnSpacing: Theme.px(8)
                rowSpacing: Theme.px(8)
                readonly property string q: palFilter.text.trim().toLowerCase()
                readonly property var shown: {
                    const list = ThemeSync.palettes
                    if (!q) return list.slice(0, 36)
                    return list.filter(p => p.name.toLowerCase().includes(q)).slice(0, 30)
                }
                Repeater {
                    model: palGrid.shown
                    delegate: MouseArea {
                        id: sw
                        required property var modelData
                        readonly property bool active: Config.s.paletteName.toLowerCase() === modelData.name.toLowerCase()
                        width: Math.floor((palGrid.width - Theme.px(16)) / 3)
                        height: Theme.px(56)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ThemeSync.selectPalette(modelData.name)
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.px(10)
                            color: sw.active ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.14)
                                 : Qt.rgba(1, 1, 1, sw.containsMouse ? 0.08 : 0.04)
                            border.width: sw.active ? Theme.px(1.5) : 1
                            border.color: sw.active ? Theme.primary : Qt.rgba(1, 1, 1, 0.08)
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                        Column {
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.px(10) }
                            spacing: Theme.px(6)
                            Row {
                                spacing: Theme.px(4)
                                Repeater {
                                    model: sw.modelData.swatches
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: Theme.px(14); height: Theme.px(14)
                                        radius: width / 2
                                        color: modelData
                                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
                                    }
                                }
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sw.modelData.name
                                color: sw.active ? Theme.primary : Theme.pillText
                                font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: sw.active ? Font.Bold : Font.Normal }
                            }
                        }
                    }
                }
            }
        }
    }

    SettingGroup {
        title: "Motion & Pill Feel"
        SettingChoice { label: "Animations"; hint: "Game mode turns them off by itself"; key: "motion"
            options: [{ v: 1.0, t: "Full" }, { v: 0.5, t: "Calm" }, { v: 0, t: "Off" }] }
        SettingChoice {
            label: "Pause for games"
            hint: Desk.gameMode ? "Paused now" + ((Desk.gameApp || Desk.standaloneGameApp) ? "  ·  " + (Desk.gameApp || Desk.standaloneGameApp) : "")
                : (Desk.noctaliaGame ? "Noctalia sees " + Desk.gameApp + ", not focused" : Desk.hasNoctalia ? "Follows Noctalia's game mode" : "Detects Steam/gamescope windows")
            key: "gamePause"
            options: [{ v: "focused", t: "Game focused" }, { v: "noctalia", t: "Any game open" }, { v: "off", t: "Never" }]
        }
        SettingToggle { label: "Liquid morph"; hint: "The pill squashes and springs back when it changes shape"; key: "liquid" }
        SettingToggle { label: "Lean toward the cursor"; hint: "Hovering makes the pill lean and swell a little"; key: "lean" }
        SettingToggle { label: "Wavy progress"; hint: "Song and timer rings wiggle; the song one moves with the bass"; key: "wavy" }
        SettingChoice { label: "Volume OSD"; hint: "Dial = glass knob in the middle of the screen"; key: "osdStyle"
            options: [{ v: "dial", t: "Dial" }, { v: "pill", t: "Pill" }] }
    }

    SettingGroup {
        title: "Control Center"
        SettingToggle { label: "Lively Control Center"; hint: "Springy presses, bead sliders and tiles rising in; same colours as before"; key: "ccLively" }
        SettingToggle { label: "Liquid Control Center"; hint: "Floating glass cards with edge light and springy tiles, instead of a solid panel"; key: "ccLiquid" }
    }

    SettingGroup {
        title: "Screen Frame"
        SettingChoice { label: "Screen frame"; hint: "A band around the screen, hanging off Noctalia's bar"; key: "frame"
            options: [{ v: "work", t: "Work" }, { v: "all", t: "All" }, { v: "off", t: "Off" }] }
        SettingSlide { visible: Config.s.frame !== "off"; label: "Frame width"; key: "frameWidth"; from: 3; to: 14; step: 1; fmt: v => Math.round(v) + "" }
        SettingSlide { visible: Config.s.frame !== "off"; label: "Frame opacity"; key: "frameOpacity"; from: 0.2; to: 1.0; step: 0.04; fmt: v => Math.round(v * 100) + "%" }
    }

    SettingGroup {
        title: "Lock Screen"
        SettingToggle { label: "Lock before sleep"; hint: "The screen locks when the machine suspends or closes the lid"; key: "lockOnSuspend" }
        SettingSlide { label: "Lock when idle"; hint: "Counts only when nothing holds the screen awake (music or video does)"; key: "lockIdleMin"; from: 0; to: 60; step: 1; fmt: v => v < 1 ? "Off" : Math.round(v) + " min" }
    }
}
        SettingSlide { label: "Screensaver after"; hint: "Stars and a drifting clock once you have been idle this long (not while video, a call or caffeine holds the screen awake). Any key or mouse move ends it"; key: "screensaverMin"; from: 0; to: 60; step: 1; fmt: v => v < 1 ? "Off" : Math.round(v) + " min" }
        SettingSlide { label: "Screensaver after"; hint: "Stars and a drifting clock once you have been idle this long (not while video, a call or caffeine holds the screen awake). Any key or mouse move ends it"; key: "screensaverMin"; from: 0; to: 60; step: 1; fmt: v => v < 1 ? "Off" : Math.round(v) + " min" }
        SettingToggle { label: "Not while sound plays"; hint: "Keeps the screensaver away while a video or music is actually playing, even if the app never told the desktop"; key: "screensaverSkipAudio" }
