import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

// The lock screen: one surface per monitor with the wallpaper dimmed and blurred, a clock, and the password dots.
// Typing is shared across monitors (Lock.typed), so it works on whichever one has the keyboard.
Scope {
    WlSessionLock {
        id: lock
        locked: Lock.locked

        WlSessionLockSurface {
            id: surf
            color: Theme.base

            Item {
                id: scene
                anchors.fill: parent
                focus: true
                Component.onCompleted: forceActiveFocus()

                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Lock.submit()
                    else if (e.key === Qt.Key_Backspace) Lock.backspace()
                    else if (e.key === Qt.Key_Escape) Lock.clear()
                    else if (e.text.length > 0 && e.text.charCodeAt(0) >= 32 && !(e.modifiers & (Qt.ControlModifier | Qt.MetaModifier))) Lock.type(e.text)
                    else return
                    e.accepted = true
                }

                // wallpaper, dimmed
                Image {
                    id: bg
                    anchors.fill: parent
                    readonly property var d: Wall.descFor(surf.screen?.name ?? "")
                    source: d.kind === "image" && d.path ? "file://" + d.path : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(1920, 1080)
                    asynchronous: true
                    visible: false
                }
                MultiEffect {
                    anchors.fill: parent
                    source: bg
                    visible: bg.status === Image.Ready
                    blurEnabled: true; blurMax: 48; blur: 1.0
                    brightness: -0.35
                }
                Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, bg.status === Image.Ready ? 0.35 : 1) }

                // Gentle festive snowfall on the lock screen
                Item {
                    anchors.fill: parent
                    visible: Desk.festive && Config.s.lockSnow && Motion.scale > 0
                    clip: true
                    Repeater {
                        model: 48
                        delegate: Rectangle {
                            id: lf
                            required property int index
                            readonly property real seed: (index * 9301 + 49297) % 233280 / 233280
                            width: Theme.px(2.5 + seed * 4.0); height: width; radius: width / 2
                            color: "white"
                            opacity: 0.25 + seed * 0.45
                            x: (parent.width * ((index * 0.6180339) % 1)) + Math.sin(y / Theme.px(32) + index) * Theme.px(14)
                            NumberAnimation on y {
                                running: parent.visible
                                loops: Animation.Infinite
                                from: -Theme.px(16) - lf.seed * parent.height
                                to: parent.height + Theme.px(16)
                                duration: 7000 + lf.seed * 8000
                            }
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.px(18)
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, Config.s.clock24 ? "HH:mm" : "h:mm")
                        color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(120); weight: Font.Bold }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                        color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(22) }
                    }
                    Text {
                        visible: Desk.festive && Config.s.holidayCountdown
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "❄  " + Desk.holidayCountdown(clock.date)
                        color: Theme.primary
                        font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold; letterSpacing: Theme.px(1.5) }
                    }
                    Item { width: 1; height: Theme.px(24) }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Theme.px(360); height: Theme.px(54); radius: height / 2
                        color: Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1.5
                        border.color: Lock.statusIsError && Lock.status !== "" ? Theme.error : Qt.rgba(1, 1, 1, 0.18)
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                        Row {
                            anchors.centerIn: parent
                            spacing: Theme.px(9)
                            visible: Lock.typed.length > 0
                            Repeater {
                                model: Math.min(Lock.typed.length, 20)
                                delegate: Rectangle { width: Theme.px(11); height: width; radius: width / 2; color: Theme.pillText }
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: Lock.typed.length === 0
                            text: Lock.user; color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(15) }
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: Theme.px(22)
                        text: Lock.status
                        color: Lock.statusIsError ? Theme.error : Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(14) }
                    }
                }
                SystemClock { id: clock; precision: SystemClock.Minutes }
            }
        }
    }
}
