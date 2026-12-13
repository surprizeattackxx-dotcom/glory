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
        title: "Layout"
        SettingChoice { label: "Control center layout"; hint: "Tahoe = macOS 26 glass modules. New = media and system on the left, toggles and tall sliders on the right. Classic = the old page of tiles"; key: "ccLayout"
            options: [{ v: "tahoe", t: "Tahoe" }, { v: "new", t: "New" }, { v: "classic", t: "Classic" }] }
        SettingToggle { label: "Lively Control Center"; hint: "Springy presses, bead sliders and tiles rising in; same colours as before"; key: "ccLively" }
        SettingToggle { label: "Liquid Control Center"; hint: "Floating glass cards with edge light and springy tiles, instead of a solid panel"; key: "ccLiquid" }
        SettingToggle { label: "App volumes + output picker"; key: "mixer" }
    }

    SettingGroup {
        title: "Profile"
        SettingToggle { label: "Profile card"; hint: "Control center: avatar, name, uptime and quick buttons at the top"; key: "ccProfile" }
        SettingRow { label: "Name on the card"; hint: Config.s.profileName || "from the account (currently: " + Profile.fullName + ")"
            SettingField { width: Theme.px(200); placeholder: "type a name, enter"; onAccepted: { Config.s.profileName = text.trim(); text = "" } onEscaped: {} } }
        SettingRow { label: "Avatar"; hint: Config.s.avatarPath || "~/.face.icon"
            SettingBtn { label: "Choose…"; onClicked: Profile.pickAvatar() }
            SettingBtn { visible: Config.s.avatarPath !== ""; label: "Reset"; onClicked: Config.s.avatarPath = "" } }
    }

    SettingGroup {
        title: "Icon buttons"
        SettingDock {}
    }
}
