import QtQuick
import qs.core
import qs.components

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
        SettingToggle { label: "Pill pet"; hint: "Pixel companion that bops to music, alerts on notifications, and naps in DND"; key: "showPet" }
        Item {
            visible: Config.s.showPet || Config.s.dwPet
            width: parent.width; height: petGrid.implicitHeight + Theme.px(6)
            Grid {
                id: petGrid
                y: Theme.px(2)
                width: parent.width; columns: 5; spacing: Theme.px(6)
                readonly property real cellW: (width - spacing * 4) / 5
                Repeater {
                    model: [
                        { v: "cat",     t: "Cat" },
                        { v: "dog",     t: "Dog" },
                        { v: "fox",     t: "Fox" },
                        { v: "frog",    t: "Frog" },
                        { v: "ghost",   t: "Ghost" },
                        { v: "slime",   t: "Slime" },
                        { v: "dino",    t: "Dino" },
                        { v: "bot",     t: "Bot" },
                        { v: "owl",     t: "Owl" },
                        { v: "axolotl", t: "Axolotl" }
                    ]
                    delegate: Rectangle {
                        id: petCard
                        required property var modelData
                        readonly property bool active: (Config.s.petSpecies || "cat") === modelData.v
                        width: petGrid.cellW; height: Theme.px(56); radius: Theme.px(10)
                        color: active ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.14)
                             : petMa.containsMouse ? Theme.pillHi : Theme.pill
                        border.width: active ? 1.5 : 1
                        border.color: active ? Theme.primary : Theme.hairline
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Column {
                            anchors.centerIn: parent; spacing: Theme.px(4)
                            PillPet {
                                anchors.horizontalCenter: parent.horizontalCenter
                                species: petCard.modelData.v
                                preview: true
                                pxSize: Math.max(2, Math.round(Theme.px(3)))
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: petCard.modelData.t
                                color: petCard.active ? Theme.primary : Theme.pillText
                                font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: petCard.active ? Font.Bold : Font.Medium }
                            }
                        }
                        MouseArea {
                            id: petMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: Config.s.petSpecies = petCard.modelData.v
                        }
                    }
                }
            }
        }
        SettingToggle { visible: Config.s.showPet || Config.s.dwPet; label: "   Live reactions"; hint: "Reacts to weather, CPU/GPU heat, Discord calls, recording, Steam downloads, breaks & Night Light"; key: "petReactions" }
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
}
