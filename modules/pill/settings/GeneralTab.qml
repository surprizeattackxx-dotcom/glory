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
                        Rectangle { anchors.fill: parent; radius: height / 2; color: mon.on ? Theme.pillText : Theme.wash(0.07) }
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
                        Rectangle { anchors.fill: parent; radius: height / 2; color: tvMon.on ? Theme.pillText : Theme.wash(0.07) }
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
                        Rectangle { anchors.fill: parent; radius: height / 2; color: recMon.on ? Theme.pillText : Theme.wash(0.07) }
                        Text { id: recl; anchors.centerIn: parent; text: recMon.modelData.name
                            color: recMon.on ? Theme.pitch : Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: recMon.on ? Font.Bold : Font.Normal } }
                    }
                }
            }
        }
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
        SettingChoice { label: "Bottom style"; hint: "Pill = the three islands. Dock = a macOS Tahoe dock (pinned and running apps, Control Center, Trash); panels open above it"; key: "bottomStyle"
            options: [{ v: "pill", t: "Pill" }, { v: "dock", t: "Tahoe Dock" }] }
        SettingChoice { visible: Config.s.bottomStyle === "dock"; label: "   Dock size"; hint: "Icon tile in points (Tahoe default 48)"; key: "dockIcon"
            options: [{ v: 36, t: "Small" }, { v: 48, t: "Default" }, { v: 64, t: "Large" }] }
        SettingToggle { visible: Config.s.bottomStyle === "dock"; label: "   Control Center in the dock"; key: "dockCc" }
        SettingToggle { visible: Config.s.bottomStyle === "dock"; label: "   Trash in the dock"; key: "dockTrash" }
        SettingToggle { visible: Config.s.bottomStyle === "dock"; label: "   Downloads stack"; key: "dockDownloads" }
        SettingChoice { visible: Config.s.bottomStyle === "dock" && Config.s.dockDownloads; label: "   Downloads opens as"; hint: "Fan = the newest files arc up out of the dock. Grid = a glass panel. Auto = fan up to 12 items, then grid"; key: "dockStack"
            options: [{ v: "fan", t: "Fan" }, { v: "grid", t: "Grid" }, { v: "auto", t: "Auto" }] }
    }

    SettingGroup {
        title: "Productivity & Ownership"
        SettingToggle { label: "Clipboard history"; hint: "Type ; in Spotlight to paste something you copied"; key: "clipHist" }
        SettingToggle { label: "Screen time"; hint: "Counts the focused app per day while you're at the machine"; key: "screenTime" }
        SettingToggle { label: "Own notifications"; hint: "GLORY acts as the notification daemon (cutover disables Noctalia's daemon)"; key: "ownNotifs" }
        SettingToggle { label: "Own polkit prompts"; hint: "GLORY shows admin password prompts instead of Noctalia's agent"; key: "ownPolkit" }
    }

    SettingGroup {
        title: "Clock"
        SettingToggle { label: "Song-progress ring"; key: "showClockRing" }
        SettingToggle { label: "24-hour time"; key: "clock24" }
        SettingToggle { label: "Show the date"; key: "showDate" }
    }
}
