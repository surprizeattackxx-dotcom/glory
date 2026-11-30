pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Cross-module UI state; flipped by IPC and global shortcuts.
Singleton {
    id: root
    property bool launcherOpen: false
    property bool overviewOpen: false
    property bool sessionOpen: false
    property bool pickerOpen: false
    property bool teamOpen: false
    property bool walker: false
    property bool controlOpen: false
    // the pill: which state it is morphed into ("" bar, "spotlight", "control") and on which monitor
    property string pillState: ""
    property string pillScreen: ""
    property bool dnd: false
    property string spotlightSeed: ""
    property int settingsTab: 0
    // spotlight opens on the focused monitor; launcherOpen stays the public toggle
    onLauncherOpenChanged: {
        if (launcherOpen) { pillScreen = Hyprland.focusedMonitor?.name ?? pillScreen; pillState = "spotlight" }
        else if (pillState === "spotlight") pillState = ""
    }
    onPillStateChanged: if (pillState !== "spotlight" && launcherOpen) launcherOpen = false
    property string focusedScreen: ""              // name of the monitor that has focus
    property bool gameMode: false
    // Noctalia still draws a 60px top bar on the work monitors; GLORY floats below it until that is switched off
    property int topInset: 64

    // which monitor plays which role
    readonly property string viewport: "HDMI-A-1"
    readonly property var helm: ["DP-1"]
    readonly property var deck: ["DP-2"]
    function roleOf(name) { return name === viewport ? "viewport" : helm.indexOf(name) >= 0 ? "helm" : deck.indexOf(name) >= 0 ? "deck" : "extra" }

    // Rebuilt shell sits beside Noctalia while testing; this switch decides who owns the notification bus.
    property bool ownNotifications: false
}
