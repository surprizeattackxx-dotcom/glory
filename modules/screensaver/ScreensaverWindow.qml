import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

// One black overlay per monitor: slow twinkling stars, optional ASCII art (AsciiScene) and a clock that drifts around (so nothing burns in).
// Any key, click, scroll or real mouse movement ends it.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    visible: Screensaver.active
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "black"
    WlrLayershell.namespace: "glory-screensaver"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property real armedAt: 0
    onVisibleChanged: if (visible) { armedAt = Date.now(); scene.forceActiveFocus() }
    // ignore the pointer events that arrive as the window maps. A function, not a binding: a binding is evaluated once and stays false forever
    function armed() { return Date.now() - armedAt > 700 }

    Item {
        id: scene
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => { if (win.armed()) Screensaver.stop() }

        Repeater {
            model: Config.s.screensaverStyle === "art" ? 0 : 110
            delegate: Rectangle {
                required property int index
                readonly property real s: Theme.px(index % 5 === 0 ? 5 : 3)
                x: ((index * 7919) % 1000) / 1000 * scene.width
                y: ((index * 104729) % 1000) / 1000 * scene.height
                width: s; height: s; radius: s / 2
                color: index % 9 === 0 ? Theme.primary : "white"
                opacity: 0.25
                SequentialAnimation on opacity {
                    running: win.visible; loops: Animation.Infinite
                    PauseAnimation { duration: (index * 137) % 3000 }
                    NumberAnimation { to: 1.0; duration: 1800 + (index * 53) % 2200; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.18; duration: 1800 + (index * 71) % 2600; easing.type: Easing.InOutSine }
                }
            }
        }

        AsciiScene { anchors.fill: parent; running: win.visible; visible: Config.s.screensaverStyle !== "stars" }

        Column {
            id: clock
            spacing: Theme.px(6)
            property real t: 0
            NumberAnimation on t { from: 0; to: Math.PI * 2; duration: 240000; loops: Animation.Infinite; running: win.visible }
            x: (scene.width - width) / 2 + Math.sin(t * 3) * (scene.width - width) * 0.32
            y: (scene.height - height) / 2 + Math.cos(t * 2) * (scene.height - height) * 0.30
            Text { id: hm; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.pillText; opacity: 0.8
                text: Qt.formatTime(tick.now, "h:mm"); font { family: Theme.fontMono; pixelSize: Theme.px(96); weight: Font.Light } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.pillDim
                text: Qt.formatDate(tick.now, "dddd, MMMM d"); font { family: Theme.fontMono; pixelSize: Theme.px(18) } }
            Timer { id: tick; property date now: new Date(); interval: 1000; running: win.visible; repeat: true; onTriggered: now = new Date() }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            property real lx: -1; property real ly: -1
            onPositionChanged: m => { if (lx >= 0 && win.armed() && Math.abs(m.x - lx) + Math.abs(m.y - ly) > 6) Screensaver.stop(); lx = m.x; ly = m.y }
            onPressed: if (win.armed()) Screensaver.stop()
            onWheel: if (win.armed()) Screensaver.stop()
            cursorShape: Qt.BlankCursor
        }
    }
}
