import QtQuick
import Quickshell
import qs.core

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    SettingGroup {
        title: "Monitors"
        SettingRow {
            label: "Show the pill on"; hint: Desk.hasNoctalia ? "Noctalia keeps the top bar either way" : "Work monitors get the bottom pill"
            Row {
                spacing: Theme.px(4)
                Repeater {
                    model: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")
                    delegate: MouseArea {
                        id: mon
                        required property var modelData
                        readonly property bool on: Array.from(Config.s.pillScreens).indexOf(modelData.name) >= 0
                        width: ml.implicitWidth + Theme.px(18); height: Theme.px(26)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.toggleScreen(modelData.name)
                        Rectangle { anchors.fill: parent; radius: height / 2; color: mon.on ? Theme.pillText : Qt.rgba(1, 1, 1, 0.07) }
                        Text { id: ml; anchors.centerIn: parent; text: mon.modelData.name
                            color: mon.on ? Theme.pitch : Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: mon.on ? Font.Bold : Font.Normal } }
                    }
                }
            }
        }
        SettingRow {
            label: "TV / Viewport screen"; hint: "Gets the TV clock, now-playing screen and depth hero role"
            Row {
                spacing: Theme.px(4)
                Repeater {
                    model: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")
                    delegate: MouseArea {
                        id: tvMon
                        required property var modelData
                        readonly property bool on: Config.s.viewportScreen === modelData.name
                        width: tvl.implicitWidth + Theme.px(18); height: Theme.px(26)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.s.viewportScreen = tvMon.on ? "" : modelData.name
                        Rectangle { anchors.fill: parent; radius: height / 2; color: tvMon.on ? Theme.pillText : Qt.rgba(1, 1, 1, 0.07) }
                        Text { id: tvl; anchors.centerIn: parent; text: tvMon.modelData.name
                            color: tvMon.on ? Theme.pitch : Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: tvMon.on ? Font.Bold : Font.Normal } }
                    }
                }
            }
        }
        SettingRow {
            label: "Screen recorder monitor"; hint: "Monitor captured when starting a recording"
            Row {
                spacing: Theme.px(4)
                Repeater {
                    model: Quickshell.screens.filter(s => s.name !== "WAYLAND-1")
                    delegate: MouseArea {
                        id: recMon
                        required property var modelData
                        readonly property bool on: Config.s.recMonitor === modelData.name
                        width: recl.implicitWidth + Theme.px(18); height: Theme.px(26)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.s.recMonitor = modelData.name
                        Rectangle { anchors.fill: parent; radius: height / 2; color: recMon.on ? Theme.pillText : Qt.rgba(1, 1, 1, 0.07) }
                        Text { id: recl; anchors.centerIn: parent; text: recMon.modelData.name
                            color: recMon.on ? Theme.pitch : Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: recMon.on ? Font.Bold : Font.Normal } }
                    }
                }
            }
        }
    }

    SettingGroup {
        title: "Outline Gauge"
        SettingToggle { label: "System gauge on the outline"; hint: "Lines around the pill fill with load"; key: "gauge" }
        SettingToggle { visible: Config.s.gauge; label: "CPU  (outer)"; key: "gaugeCpu" }
        SettingToggle { visible: Config.s.gauge; label: "VRAM  (middle)"; key: "gaugeVram" }
        SettingToggle { visible: Config.s.gauge; label: "RAM  (inner)"; key: "gaugeRam" }
    }

    SettingGroup {
        title: "Islands & Popups"
        SettingToggle { label: "Goo"; hint: "Liquid necks stretch between the pills when the middle one morphs"; key: "goo" }
        SettingToggle { label: "Edge quick-actions drawer"; hint: "Bump the right edge of a work monitor to slide out quick toggles"; key: "edgeDrawer" }
        SettingToggle { label: "File shelf"; hint: "Drop files on the middle pill to park them"; key: "shelf" }
        SettingToggle { label: "Screenshot island"; hint: "A thumbnail with Save, Annotate and Open after a screenshot"; key: "shotIsland" }
        SettingChoice { label: "Desktop agent"; hint: "Who answers \"/\" in Spotlight. Either way it can only pick from GLORY's fixed actions, and you can revert within 10 s"; key: "agentBackend"
            options: [{ v: "claude", t: "Claude" }, { v: "agy", t: "Antigravity" }] }
        SettingChoice { label: "Claude model"; hint: "Used when the desktop agent is Claude"; key: "agentModel"
            options: [{ v: "sonnet", t: "Sonnet" }, { v: "opus", t: "Opus" }, { v: "haiku", t: "Haiku" }] }
        SettingChoice { label: "Antigravity model"; hint: "Used when the desktop agent is Antigravity"; key: "agyModel"
            options: [{ v: "gemini-4-carbon-low", t: "Carbon low" }, { v: "gemini-4-carbon-medium", t: "Carbon med" }, { v: "gemini-4-neon-low", t: "Neon low" }, { v: "gemini-4-hydrogen-low", t: "Hydrogen low" }] }
        SettingChoice { label: "Control center layout"; hint: "New = media and system on the left, toggles and tall sliders on the right. Classic = the old page of tiles"; key: "ccLayout"
            options: [{ v: "new", t: "New" }, { v: "classic", t: "Classic" }] }
        SettingDock {}
        SettingToggle { label: "Profile card"; hint: "Control center: avatar, name, uptime and quick buttons at the top"; key: "ccProfile" }
        SettingRow { label: "Name on the card"; hint: Config.s.profileName || "from the account (currently: " + Profile.fullName + ")"
            SettingField { width: Theme.px(200); placeholder: "type a name, enter"; onAccepted: { Config.s.profileName = text.trim(); text = "" } onEscaped: {} } }
        SettingRow { label: "Avatar"; hint: Config.s.avatarPath || "~/.face.icon"
            SettingBtn { label: "Choose…"; onClicked: Profile.pickAvatar() }
            SettingBtn { visible: Config.s.avatarPath !== ""; label: "Reset"; onClicked: Config.s.avatarPath = "" } }
        SettingToggle { label: "VPN badge"; hint: "A lock beside the network module while a VPN (WireGuard, OpenVPN, Tailscale, Proton, Mullvad) is connected"; key: "showVpn" }
        SettingToggle { label: "Colour notifications by app"; hint: "Each app gets its own accent, so Discord and KDE Connect look different at a glance"; key: "notifAppColor" }
        SettingToggle { label: "Drag for volume"; hint: "Hold the right mouse button on the pill and drag sideways. Left-drag still skips tracks and flips pages"; key: "dragVolume" }
        SettingToggle { label: "Caps Lock indicator"; hint: "A pill OSD when Caps Lock turns on or off"; key: "capsOsd" }
        SettingToggle { label: "Crash alerts"; hint: "A popup when an app crashes. Click it to have Claude read the stack trace (never the core file)"; key: "crashWatch" }
        SettingToggle { label: "Coding agents"; hint: "A chip showing Claude Code working, waiting for you, or finished, with a notice when it finishes"; key: "agentIsland" }
        SettingToggle { label: "Steam downloads"; hint: "A chip with progress and speed while Steam downloads or updates a game"; key: "dlIsland" }
        SettingToggle { label: "Notification island"; hint: "New notifications grow the pill. Noctalia keeps its own unless Own notifications is on"; key: "notifIsland" }
        SettingSlide { visible: Config.s.notifIsland || Config.s.ownNotifs; label: "Notification duration"; key: "notifMs"; from: 2000; to: 12000; step: 500; fmt: v => (v / 1000).toFixed(1) + " s" }
        SettingToggle { label: "Splashes"; hint: "Controller or headset connects, output changes, Silent"; key: "splashes" }
    }

    SettingGroup {
        title: "Audio & Reactivity"
        SettingToggle { label: "Shockwaves"; hint: "Rings leave the pill on hard bass hits"; key: "shockwave" }
        SettingToggle { label: "Beat glow"; hint: "The pill bumps and flashes on bass hits"; key: "beatGlow" }
        SettingToggle { label: "EQ follows the app"; hint: "Loads your last picked EasyEffects preset whenever an app plays"; key: "eqAuto" }
        SettingToggle { label: "Privacy dot"; hint: "Red dot while an app uses the mic, camera or screen"; key: "privacy" }
    }

    SettingGroup {
        title: "Schedules & Modes"
        SettingToggle { label: "Night light schedule"; hint: "Warm the screens on a daily schedule"; key: "nightAuto" }
        SettingSlide { label: "Night light warmth"; hint: "Lower Kelvin = warmer amber screen"; key: "nightK"; from: 2500; to: 5500; step: 100; fmt: v => Math.round(v) + " K" }
        SettingRow {
            visible: Config.s.nightAuto
            label: "   Night light window"; hint: "24h HH:MM start and end"
            Row {
                spacing: Theme.px(6)
                SettingField { width: Theme.px(90); text: Config.s.nightFrom; placeholder: "20:00"; onAccepted: Config.s.nightFrom = text.trim() || "20:00"; onEscaped: tab.escaped() }
                Text { text: "to"; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                SettingField { width: Theme.px(90); text: Config.s.nightTo; placeholder: "07:00"; onAccepted: Config.s.nightTo = text.trim() || "07:00"; onEscaped: tab.escaped() }
            }
        }
        SettingToggle { label: "Quiet hours (DND schedule)"; hint: "Silent between scheduled hours"; key: "dndAuto" }
        SettingRow {
            visible: Config.s.dndAuto
            label: "   Quiet hours window"; hint: "24h HH:MM start and end"
            Row {
                spacing: Theme.px(6)
                SettingField { width: Theme.px(90); text: Config.s.dndFrom; placeholder: "23:00"; onAccepted: Config.s.dndFrom = text.trim() || "23:00"; onEscaped: tab.escaped() }
                Text { text: "to"; color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                SettingField { width: Theme.px(90); text: Config.s.dndTo; placeholder: "07:00"; onAccepted: Config.s.dndTo = text.trim() || "07:00"; onEscaped: tab.escaped() }
            }
        }
        SettingChoice { label: "Holiday mode"; hint: "Festive mode automatically in December"; key: "season"
            options: [{ v: "auto", t: "Auto" }, { v: "on", t: "On" }, { v: "off", t: "Off" }] }
        SettingToggle { visible: Config.s.season !== "off"; label: "   Pet Santa hat"; hint: "Tiny pixel Santa hat on your pill and desktop cat"; key: "petSantaHat" }
        SettingToggle { visible: Config.s.season !== "off"; label: "   Holiday countdown"; hint: "Days until Christmas / New Year on the TV and lock screen"; key: "holidayCountdown" }
        SettingToggle { visible: Config.s.season !== "off"; label: "   Lock screen snowfall"; hint: "Gentle falling snow on the lock screen"; key: "lockSnow" }
        SettingToggle { label: "Hide resting pill bar"; hint: "Super+Shift+B toggles it too"; key: "barHidden" }
    }

    SettingGroup {
        title: "Productivity & Ownership"
        SettingToggle { label: "Clipboard history"; hint: "Type ; in Spotlight to paste something you copied"; key: "clipHist" }
        SettingToggle { label: "Screen time"; hint: "Counts the focused app per day while you're at the machine"; key: "screenTime" }
        SettingToggle { label: "Own notifications"; hint: "GLORY acts as the notification daemon (cutover disables Noctalia's daemon)"; key: "ownNotifs" }
        SettingToggle { label: "Own polkit prompts"; hint: "GLORY shows admin password prompts instead of Noctalia's agent"; key: "ownPolkit" }
    }

    SettingGroup {
        title: "On-Screen Display"
        SettingToggle { label: "Volume and mic in the pill"; hint: Desk.hasNoctalia ? (Config.s.hideNoctaliaOsd ? "Noctalia's OSD is muted" : "Noctalia's OSD still shows too") : "Shows a volume pill or dial when changed"; key: "osd" }
        SettingToggle { visible: Desk.hasNoctalia && Config.s.osd; label: "   Mute Noctalia's OSD"; hint: "Stops the second volume popup. Turns back on if you switch ours off"; key: "hideNoctaliaOsd" }
        SettingSlide { visible: Config.s.osd; label: "Show for"; key: "osdMs"; from: 800; to: 4000; step: 100; fmt: v => (v / 1000).toFixed(1) + " s" }
    }
}
