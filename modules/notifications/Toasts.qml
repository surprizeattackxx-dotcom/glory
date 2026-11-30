import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.core
import qs.components

// Notification server + toasts. Off by default (Desk.ownNotifications): Noctalia owns org.freedesktop.Notifications
// today, and only one daemon can. Flip the flag after Noctalia's notifications are disabled.
Scope {
    id: root
    property var history: []

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        keepOnReload: true
        onNotification: n => { n.tracked = true; root.history = [n, ...root.history].slice(0, 50) }
    }

    PanelWindow {
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        anchors { top: true; right: true }
        implicitWidth: Theme.px(420)
        implicitHeight: Math.max(1, stack.implicitHeight + Theme.px(30))
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "glory-notif"
        WlrLayershell.layer: WlrLayer.Overlay
        visible: server.trackedNotifications.values.length > 0
        mask: Region { item: stack }

        Column {
            id: stack
            anchors { top: parent.top; right: parent.right; topMargin: Theme.px(72); rightMargin: Theme.px(16) }
            spacing: Theme.px(10)
            Repeater {
                model: server.trackedNotifications
                delegate: Glass {
                    id: toast
                    required property var modelData
                    width: Theme.px(388); height: body.implicitHeight + Theme.px(32)
                    radius: Theme.px(22)
                    fill: Qt.rgba(Theme.raised.r, Theme.raised.g, Theme.raised.b, 0.8)
                    opacity: 0; x: Theme.px(40)
                    Component.onCompleted: { opacity = 1; x = 0; dismiss.interval = modelData.expireTimeout > 0 ? modelData.expireTimeout * 1000 : 6000; dismiss.start() }
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Behavior on x { SpringAnimation { spring: Motion.toastSpring.spring; damping: Motion.toastSpring.damping; epsilon: 0.2 } }
                    Timer { id: dismiss; onTriggered: toast.modelData.expire() }
                    MouseArea { anchors.fill: parent; onClicked: toast.modelData.dismiss() }

                    Row {
                        id: body
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.px(16) }
                        spacing: Theme.px(14)
                        IconImage {
                            visible: source !== ""
                            implicitSize: Theme.px(40)
                            source: toast.modelData.image !== "" ? toast.modelData.image : Quickshell.iconPath(toast.modelData.appIcon, "")
                        }
                        Column {
                            width: parent.width - (parent.children[0].visible ? Theme.px(54) : 0)
                            spacing: Theme.px(3)
                            Text { width: parent.width; text: toast.modelData.summary; color: Theme.text; elide: Text.ElideRight; font { family: Theme.fontDisplay; pixelSize: Theme.px(16); weight: Font.DemiBold } }
                            Text { width: parent.width; visible: text !== ""; text: toast.modelData.body; color: Theme.textDim; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; font { family: Theme.fontText; pixelSize: Theme.px(13) } }
                        }
                    }
                }
            }
        }
    }
}
