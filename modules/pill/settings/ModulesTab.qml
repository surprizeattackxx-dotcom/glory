import QtQuick
import qs.core

Column {
    width: parent ? parent.width : 0
    spacing: Theme.px(2)

    SettingSection { text: "Left to right" }
    SettingToggle { label: "Workspaces"; key: "showWorkspaces" }
    SettingChoice { visible: Config.s.showWorkspaces; label: "   Style"; key: "wsStyle"
        options: [{ v: "circles", t: "Circles" }, { v: "pacman", t: "Pac-Man" }] }
    SettingToggle { visible: Config.s.showWorkspaces; label: "   App icons in workspaces"; key: "showAppIcons" }
    SettingToggle { visible: Config.s.showWorkspaces; label: "   Hover for live previews"; key: "wsPreviews" }
    SettingToggle { visible: Config.s.showWorkspaces && Config.s.wsStyle === "pacman"; label: "   Ghosts"; hint: "They haunt workspaces with windows and run when Pac-Man comes"; key: "ghosts" }
    SettingToggle { label: "Volume"; hint: "Scroll to change, click to mute"; key: "showVolume" }
    SettingToggle { label: "Network"; key: "showNetwork" }
    SettingToggle { label: "CPU · GPU"; hint: "Hover for temps, RAM and weather"; key: "showStats" }
    SettingToggle { label: "Now playing"; key: "showMedia" }
    SettingToggle { visible: Config.s.showMedia; label: "   Lyrics in the pill"; hint: "The current line replaces the title while it plays"; key: "lyricsInPill" }
    SettingToggle { visible: Config.s.showMedia; label: "   Hover for the player"; hint: "Cover, controls and synced lyrics you can click"; key: "glance" }
    SettingToggle { visible: Config.s.showMedia; label: "   Music wave"; hint: "Listens to your audio output while something plays"; key: "showWave" }
    SettingToggle { label: "Tray"; key: "showTray" }
    SettingToggle { label: "Weather"; key: "showWeather" }
    SettingToggle { label: "Control Center button"; hint: "A sliders button on the centre island that opens the Control Center"; key: "showCcButton" }
    SettingToggle { label: "Notification button"; hint: "Bell on the right island: click opens the centre, right-click toggles Silent"; key: "showBell" }
    SettingToggle { label: "Open notes count"; key: "showNotes" }
    SettingToggle { label: "GitHub streak"; hint: "Flame with your streak; hover for today's commits"; key: "showStreak" }

    SettingSection { text: "Clock" }
    SettingToggle { label: "Song-progress ring"; key: "showClockRing" }
    SettingToggle { label: "24-hour time"; key: "clock24" }
    SettingToggle { label: "Show the date"; key: "showDate" }
}
