import QtQuick
import Quickshell
import qs.core

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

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
        SettingToggle { label: "VPN badge"; hint: "A lock beside the network module while a VPN (WireGuard, OpenVPN, Tailscale, Proton, Mullvad) is connected"; key: "showVpn" }
        SettingToggle { label: "Colour notifications by app"; hint: "Each app gets its own accent, so Discord and KDE Connect look different at a glance"; key: "notifAppColor" }
        SettingToggle { label: "Drag for volume"; hint: "Hold the right mouse button on the pill and drag sideways. Left-drag still skips tracks and flips pages"; key: "dragVolume" }
        SettingToggle { label: "Caps Lock indicator"; hint: "A pill OSD when Caps Lock turns on or off"; key: "capsOsd" }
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
        title: "On-Screen Display"
        SettingToggle { label: "Volume and mic in the pill"; hint: Desk.hasNoctalia ? (Config.s.hideNoctaliaOsd ? "Noctalia's OSD is muted" : "Noctalia's OSD still shows too") : "Shows a volume pill or dial when changed"; key: "osd" }
        SettingToggle { visible: Desk.hasNoctalia && Config.s.osd; label: "   Mute Noctalia's OSD"; hint: "Stops the second volume popup. Turns back on if you switch ours off"; key: "hideNoctaliaOsd" }
        SettingSlide { visible: Config.s.osd; label: "Show for"; key: "osdMs"; from: 800; to: 4000; step: 100; fmt: v => (v / 1000).toFixed(1) + " s" }
    }
}
