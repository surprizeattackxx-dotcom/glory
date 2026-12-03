import QtQuick
import qs.core

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    SettingGroup {
        title: "Left Island · Workspaces & Apps"
        SettingToggle { label: "Workspaces"; key: "showWorkspaces" }
        SettingChoice { visible: Config.s.showWorkspaces; label: "   Style"; key: "wsStyle"
            options: [{ v: "circles", t: "Circles" }, { v: "pacman", t: "Pac-Man" }] }
        SettingToggle { visible: Config.s.showWorkspaces; label: "   App icons in workspaces"; key: "showAppIcons" }
        SettingToggle { visible: Config.s.showWorkspaces; label: "   Hover for live previews"; key: "wsPreviews" }
        SettingToggle { visible: Config.s.showWorkspaces && Config.s.wsStyle === "pacman"; label: "   Ghosts"; hint: "They haunt workspaces with windows and run when Pac-Man comes"; key: "ghosts" }
        SettingToggle { label: "Taskbar"; hint: "Clickable windows on the active workspace"; key: "showTaskbar" }
        SettingToggle { label: "Tray"; key: "showTray" }
    }

    SettingGroup {
        title: "Center Island · Media & Dev"
        SettingToggle { label: "Now playing"; key: "showMedia" }
        SettingToggle { visible: Config.s.showMedia; label: "   Lyrics in the pill"; hint: "The current line replaces the title while it plays"; key: "lyricsInPill" }
        SettingToggle { visible: Config.s.showMedia; label: "   Hover for the player"; hint: "Cover, controls and synced lyrics you can click"; key: "glance" }
        SettingToggle { visible: Config.s.showMedia; label: "   Music wave"; hint: "Listens to your audio output while something plays"; key: "showWave" }
        SettingToggle { label: "Control Center button"; hint: "A sliders button on the centre island that opens the Control Center"; key: "showCcButton" }
        SettingToggle { label: "Git branch chip"; hint: "Shows the active Git branch + dirty dot when a terminal or editor is focused"; key: "showGitChip" }
        SettingToggle { label: "GitHub streak"; hint: "Flame with your streak; hover for today's commits"; key: "showStreak" }
        SettingToggle { label: "Pill pet"; hint: "Pixel cat companion that bops to music, alerts on notifications, and naps in DND"; key: "showPet" }
        SettingToggle { label: "Discord voice chip"; hint: "Pulsing call timer in the pill while in a voice call (click mute, right-click focus)"; key: "showDiscordCall" }
    }

    SettingGroup {
        title: "Right Island · System & Devices"
        SettingToggle { label: "Volume"; hint: "Scroll to change, click to mute"; key: "showVolume" }
        SettingToggle { label: "Brightness"; hint: "Scroll to adjust external monitor brightness (ddcutil)"; key: "showBrightness" }
        SettingSlide { visible: Config.s.showBrightness; label: "   ddcutil display"; hint: "Monitor index passed to ddcutil --display"; key: "ddcDisplay"; from: 1; to: 4; step: 1; fmt: v => "#" + Math.round(v) }
        SettingToggle { label: "Network"; key: "showNetwork" }
        SettingToggle { label: "CPU · GPU"; hint: "Hover for temps, RAM and weather"; key: "showStats" }
        SettingToggle { label: "Updates & failed units"; hint: "Badge in the right island when pacman/flatpak updates or failed services exist"; key: "showUpdates" }
        SettingToggle { label: "Weather"; key: "showWeather" }
        SettingToggle { label: "Open notes count"; key: "showNotes" }
        SettingToggle { label: "Notification button"; hint: "Bell on the right island: click opens the centre, right-click toggles Silent"; key: "showBell" }
        SettingToggle { label: "Phone (KDE Connect)"; hint: "Battery when paired; click to ping, right-click sends clipboard"; key: "showPhone" }
        SettingToggle { label: "TV Remote"; hint: "Quick button for the ADB TV remote panel"; key: "showTv" }
        SettingRow { visible: Config.s.showTv; label: "   TV ADB address"; hint: "host:port for adb connect"
            SettingField { text: Config.s.tvAddr; placeholder: "192.168.1.103:5555"; onAccepted: Config.s.tvAddr = text.trim() || "192.168.1.103:5555"; onEscaped: tab.escaped() } }
    }

    SettingGroup {
        title: "Clock"
        SettingToggle { label: "Song-progress ring"; key: "showClockRing" }
        SettingToggle { label: "24-hour time"; key: "clock24" }
        SettingToggle { label: "Show the date"; key: "showDate" }
    }
}
