import QtQuick
import qs.core
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: Theme.px(4)

    SettingGroup {
        title: "Theme Engine"
        SettingToggle { label: "Own app & system themes"; hint: "Write GTK, Kitty, Hyprland and app templates when GLORY's palette changes"; key: "ownTheme" }
        SettingRow {
            label: "Apply palette now"
            hint: ThemeSync.writes > 0 ? ThemeSync.writes + " syncs this session" : "Writes all enabled templates immediately"
            SettingBtn { label: "Apply now"; onClicked: ThemeSync.apply(true) }
        }
    }

    SettingGroup {
        title: "Core Targets"
        Repeater {
            model: ThemeSync.targets.filter(t => t.group === "core")
            delegate: SettingRow {
                required property var modelData
                label: modelData.name
                hint: modelData.output
                SettingSwitch {
                    on: Array.from(Config.s.tplDisabled).indexOf(modelData.id) < 0
                    onToggled: Config.toggleTpl(modelData.id)
                }
            }
        }
    }

    SettingGroup {
        title: "GLORY Templates"
        Repeater {
            model: ThemeSync.targets.filter(t => t.group === "app")
            delegate: SettingRow {
                required property var modelData
                label: modelData.name
                hint: modelData.output
                SettingSwitch {
                    on: Array.from(Config.s.tplDisabled).indexOf(modelData.id) < 0
                    onToggled: Config.toggleTpl(modelData.id)
                }
            }
        }
    }

    SettingGroup {
        visible: ThemeSync.targets.some(t => t.group === "user")
        title: "User Templates (templates.toml)"
        Repeater {
            model: ThemeSync.targets.filter(t => t.group === "user")
            delegate: SettingRow {
                required property var modelData
                label: modelData.name
                hint: modelData.output
                SettingSwitch {
                    on: Array.from(Config.s.tplDisabled).indexOf(modelData.id) < 0
                    onToggled: Config.toggleTpl(modelData.id)
                }
            }
        }
    }

    SettingGroup {
        visible: ThemeSync.targets.some(t => t.group === "community")
        title: "App Templates (Community)"
        Repeater {
            model: ThemeSync.targets.filter(t => t.group === "community")
            delegate: SettingRow {
                required property var modelData
                label: modelData.name
                hint: modelData.output
                SettingSwitch {
                    on: Array.from(Config.s.tplDisabled).indexOf(modelData.id) < 0
                    onToggled: Config.toggleTpl(modelData.id)
                }
            }
        }
    }
}
