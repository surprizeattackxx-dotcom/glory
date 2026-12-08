import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services
import qs.components

// Session menu. Anything destructive needs a hold: a ring fills while the key/mouse is down.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-session"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function close() { Desk.sessionOpen = false }

    readonly property var actions: [
        { name: "Lock",      glyph: "\uf023", hold: false, run: () => { if (!Lock.lock() && Desk.hasNoctalia) Quickshell.execDetached([Desk.noctalia, "msg", "session", "lock"]) } },
        { name: "Suspend",   glyph: "\uf186", hold: false, run: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { name: "Log out",   glyph: "\uf2f5", hold: true,  run: () => Quickshell.execDetached(["systemd-run", "--user", "--collect", "--unit=glory-logout", Quickshell.shellPath("scripts/logout.sh")]) },
        { name: "Reboot",    glyph: "\uf021", hold: true,  run: () => Quickshell.execDetached(["systemctl", "reboot"]) },
        { name: "Shut down", glyph: "\uf011", hold: true,  run: () => Quickshell.execDetached(["systemctl", "poweroff"]) }
    ]

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.02, 0.03, 0.07, 0.78)
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: win.close() }
        focus: true
        Keys.onEscapePressed: win.close()
    }

    Row {
        anchors.centerIn: parent
        spacing: Theme.px(26)
        Repeater {
            model: win.actions
            delegate: Item {
                id: btn
                required property var modelData
                required property int index
                width: Theme.px(150); height: Theme.px(170)
                property real hold: 0            // 0..1 while pressed
                NumberAnimation on hold { id: fill; running: false; to: 1; duration: 900 }
                onHoldChanged: if (hold >= 1) { fill.stop(); win.close(); modelData.run() }
                opacity: 0
                Component.onCompleted: arrive.start()
                SequentialAnimation { id: arrive
                    PauseAnimation { duration: index * 40 }
                    NumberAnimation { target: btn; property: "opacity"; to: 1; duration: 220 }
                }

                Glass {
                    anchors.fill: parent
                    radius: Theme.rCard
                    fill: ma.containsMouse ? Theme.glassHi : Theme.glass
                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.px(16)
                        Item {
                            width: Theme.px(76); height: Theme.px(76); anchors.horizontalCenter: parent.horizontalCenter
                            // hold ring
                            Canvas {
                                anchors.fill: parent
                                visible: btn.modelData.hold
                                property real v: btn.hold
                                onVChanged: requestPaint()
                                onPaint: {
                                    const c = getContext("2d"); c.reset()
                                    c.lineWidth = 4; c.lineCap = "round"
                                    c.strokeStyle = Qt.rgba(1, 1, 1, 0.12); c.beginPath(); c.arc(width / 2, height / 2, width / 2 - 3, 0, Math.PI * 2); c.stroke()
                                    c.strokeStyle = Theme.primary; c.beginPath(); c.arc(width / 2, height / 2, width / 2 - 3, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * v); c.stroke()
                                }
                            }
                            Glyph { anchors.centerIn: parent; text: btn.modelData.glyph; size: Theme.px(30); color: ma.containsMouse ? Theme.primary : Theme.text }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: btn.modelData.name
                            color: Theme.text
                            font { family: Theme.fontDisplay; pixelSize: Theme.px(17); weight: Font.Medium }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: btn.modelData.hold ? "hold" : ""
                            color: Theme.textFaint
                            font { family: Theme.fontMono; pixelSize: Theme.px(11); letterSpacing: Theme.px(2) }
                        }
                    }
                    MouseArea {
                        id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onPressed: btn.modelData.hold ? fill.restart() : (win.close(), btn.modelData.run())
                        onReleased: { fill.stop(); btn.hold = 0 }
                    }
                }
            }
        }
    }
}
