import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.components

// Wallpaper picker: the choices as tilted cards in a row, the selected one in front.
// Left/Right or wheel to browse, Enter or click to apply. The shell recolours itself to the choice.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function close() { Desk.pickerOpen = false }
    readonly property var items: Wall.choices
    property int sel: Math.max(0, items.findIndex(c => c.kind === Wall.current.kind && c.path === Wall.current.path))
    property real pos: sel
    Behavior on pos { SpringAnimation { spring: 4.2; damping: 0.4; epsilon: 0.001 } }

    function go(d) { sel = Math.max(0, Math.min(items.length - 1, sel + d)) }
    // type a letter to jump to the next wallpaper whose name starts with it
    function jumpTo(ch) {
        const n = items.length
        for (let k = 1; k <= n; k++) { const i = (sel + k) % n; if ((items[i].name ?? "").toLowerCase().startsWith(ch)) { sel = i; return } }
    }
    function pick() { Wall.apply(items[sel]); close() }
    // Pre-cut the highlighted wallpaper once browsing settles on it.
    onSelChanged: precut.restart()
    Timer {
        id: precut; interval: 600; running: true
        onTriggered: { const c = win.items[win.sel]; if (c && c.kind === "image") Wall.prepare(c.path) }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.02, 0.03, 0.07, 0.74)
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: win.close(); onWheel: w => win.go(w.angleDelta.y > 0 ? -1 : 1) }
        focus: true
        Keys.onEscapePressed: win.close()
        Keys.onLeftPressed: win.go(-1)
        Keys.onRightPressed: win.go(1)
        Keys.onPressed: e => {
            if (e.key === Qt.Key_PageDown) { win.go(10); e.accepted = true }
            else if (e.key === Qt.Key_PageUp) { win.go(-10); e.accepted = true }
            else if (e.key === Qt.Key_Home) { win.go(-9999); e.accepted = true }
            else if (e.key === Qt.Key_End) { win.go(9999); e.accepted = true }
            else if (e.text.length === 1 && /[a-z0-9]/i.test(e.text)) { win.jumpTo(e.text.toLowerCase()); e.accepted = true }
        }
        Keys.onReturnPressed: win.pick()
        Keys.onEnterPressed: win.pick()
    }

    Item {
        id: stage
        anchors.fill: parent
        readonly property real cw: Theme.px(560)
        readonly property real ch: Theme.px(330)

        Repeater {
            model: win.items
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property real d: index - win.pos
                readonly property real ad: Math.abs(d)
                visible: ad < 3.6
                width: stage.cw; height: stage.ch
                x: stage.width / 2 - width / 2 + d * stage.cw * 0.62 + Math.sign(d) * Math.min(1, ad) * stage.cw * 0.28
                y: stage.height / 2 - height / 2 - Theme.px(30)
                z: 100 - ad * 10
                scale: 1 - Math.min(ad, 3) * 0.13
                opacity: 1 - Math.max(0, ad - 2.2) * 0.7
                transform: Rotation {
                    origin.x: card.width / 2; origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: -Math.max(-1, Math.min(1, card.d)) * 44
                }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.px(22)
                    color: Theme.card
                    border.width: card.ad < 0.5 ? 2 : 1
                    border.color: card.ad < 0.5 ? Theme.primary : Theme.hairline
                    Image {
                        anchors.fill: parent
                        visible: card.modelData.kind === "image"
                        source: card.modelData.kind === "image" && card.ad < 3.2 ? "file://" + card.modelData.path : ""
                        sourceSize: Qt.size(stage.cw * 1.2, stage.ch * 1.2)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // the live scene card: a painted sketch of the scene in the current mood
                    Rectangle {
                        anchors.fill: parent; visible: card.modelData.kind === "scene"
                        gradient: Gradient {
                            GradientStop { position: 0; color: Scene.colA }
                            GradientStop { position: 0.6; color: Qt.darker(Scene.colB, 2.2) }
                            GradientStop { position: 1; color: Qt.darker(Scene.colC, 2.6) }
                        }
                        Rectangle { x: parent.width * 0.66; y: parent.height * 0.18; width: parent.height * 0.5; height: width; radius: width / 2
                            gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(Scene.colD, 1.2) } GradientStop { position: 1; color: Qt.darker(Scene.colB, 1.6) } } }
                        Text { anchors { left: parent.left; bottom: parent.bottom; margins: Theme.px(18) } text: "LIVE"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(12); letterSpacing: Theme.px(4) } }
                    }
                    MouseArea { anchors.fill: parent; onClicked: card.ad < 0.5 ? win.pick() : (win.sel = card.index) }
                }
                // reflection-ish ground shadow
                Rectangle { anchors { top: parent.bottom; topMargin: Theme.px(6); horizontalCenter: parent.horizontalCenter } width: parent.width * 0.8; height: Theme.px(18); radius: height / 2; color: Qt.rgba(0, 0, 0, 0.35); opacity: card.ad < 0.5 ? 1 : 0.4 }
            }
        }

        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(120) }
            spacing: Theme.px(8)
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.items[win.sel]?.name ?? ""; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.px(26); weight: Font.DemiBold } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "left / right browse    page up / down jump 10    type a letter to jump    enter apply    esc close"; color: Theme.textFaint; font { family: Theme.fontMono; pixelSize: Theme.px(12); letterSpacing: Theme.px(2) } }
        }
    }
}
