pragma Singleton
import QtQuick
import Quickshell

// Cross-module UI state; flipped by IPC and global shortcuts.
Singleton {
    id: root
    property bool launcherOpen: false
    property bool overviewOpen: false
    property bool sessionOpen: false
    property bool controlOpen: false
    property string focusedScreen: ""              // name of the monitor that has focus
    property bool gameMode: false

    // which monitor plays which role
    readonly property string viewport: "HDMI-A-1"
    readonly property var helm: ["DP-1"]
    readonly property var deck: ["DP-2"]
    function roleOf(name) { return name === viewport ? "viewport" : helm.indexOf(name) >= 0 ? "helm" : deck.indexOf(name) >= 0 ? "deck" : "extra" }

    // Rebuilt shell sits beside Noctalia while testing; this switch decides who owns the notification bus.
    property bool ownNotifications: false
}
