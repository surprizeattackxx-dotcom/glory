import QtQuick
import qs.core

SettingRow {
    id: tg
    property string key: ""
    SettingSwitch { on: Config.s[tg.key] === true; onToggled: Config.s[tg.key] = !Config.s[tg.key] }
}
