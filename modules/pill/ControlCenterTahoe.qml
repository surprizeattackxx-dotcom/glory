import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import qs.core
import qs.components
import qs.services

// Control center, macOS Tahoe layout (Settings → Control Center → layout = Tahoe). Measured on Tahoe 26
// running with Metal in a VM: a 4-column grid of 64 pt cells with 12 pt gaps (292 pt wide), no panel behind
// the modules, each module its own glass.
//   Wi-Fi capsule        | Now Playing (2x2)
//   Bluetooth capsule    |
//   Night Light capsule  | Overview ○  Displays ○
//   Stay awake ○  Shot ○ | Focus (Do Not Disturb) capsule
//   Display slider (brightness)
//   Sound slider (volume) + output picker
//   Edit Controls
// Same host contract as the other layouts: active / done() / hostScreen / hostWinY.
FocusScope {
    id: root
    property bool active: false
    signal done()
    property var hostScreen: null
    property real hostWinY: 0

    readonly property real u: Theme.t(64)        // one cell
    readonly property real g: Theme.t(12)        // gap
    readonly property real w2: u * 2 + g         // a capsule / half width
    readonly property real wAll: u * 4 + g * 3   // 292 pt
    readonly property color blue: "#0a84ff"
    implicitWidth: wAll + Theme.t(4)
    implicitHeight: col.implicitHeight + Theme.t(6)

    property real appear: 0
    NumberAnimation { id: appearAnim; target: root; property: "appear"; from: 0; to: 1; duration: Motion.ms(260); easing.type: Easing.OutCubic }
    // open: snapshot the screen while still invisible, then fade in over its blur
    onActiveChanged: if (active) { forceActiveFocus(); Net.refresh(); appearAnim.stop(); appear = 0; pickOpen = false; go.restart(); try { snap.captureFrame() } catch (e) {} }
    Timer { id: go; interval: 90; onTriggered: appearAnim.restart() }

    // ---- what's behind: one blurred, quarter-size snapshot shared by every module ----------------
    readonly property real backK: 0.25
    ScreencopyView {
        id: snap
        width: (root.hostScreen?.width ?? 2560) * root.backK; height: (root.hostScreen?.height ?? 1440) * root.backK
        captureSource: root.hostScreen
        live: false
    }
    ShaderEffectSource { id: snapTex; sourceItem: snap; hideSource: true; live: true; visible: false }
    MultiEffect {
        id: backdrop
        width: snap.width; height: snap.height
        source: snapTex
        blurEnabled: true; blur: 1.0; blurMax: 48; blurMultiplier: 1.2
        saturation: 0.35
    }
    Keys.onEscapePressed: done()
    opacity: appear
    transform: Scale { origin.x: root.width / 2; origin.y: root.height; xScale: 0.96 + 0.04 * root.appear; yScale: xScale }

    // ---- building blocks ------------------------------------------------------------------
    component Tile: MouseArea {
        id: tile
        property real r: height / 2
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        TahoeGlass { radius: tile.r; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.appear; active: tile.pressed
            backdrop: snap.hasContent ? backdrop : null; backK: root.backK }
        scale: pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
    }
    component Title: Text {
        color: "white"; elide: Text.ElideRight
        font { family: Theme.fontTahoe; pixelSize: Theme.t(13); weight: Font.DemiBold }
    }
    component Sub: Text {
        color: Qt.rgba(1, 1, 1, 0.62); elide: Text.ElideRight
        font { family: Theme.fontTahoe; pixelSize: Theme.t(12) }
    }

    // capsule: round icon well (blue while on), name, state
    component Capsule: Tile {
        id: cap
        property string glyph: ""
        property string label: ""
        property string value: ""
        property bool on: false
        width: root.w2; height: root.u
        Rectangle {
            id: well
            x: Theme.t(14); anchors.verticalCenter: parent.verticalCenter
            width: Theme.t(36); height: width; radius: width / 2
            color: cap.on ? root.blue : Qt.rgba(1, 1, 1, 0.22)
            Behavior on color { ColorAnimation { duration: 140 } }
            Glyph { anchors.centerIn: parent; text: cap.glyph; size: Theme.t(15); color: "white" }
        }
        Column {
            anchors { left: well.right; leftMargin: Theme.t(8); right: parent.right; rightMargin: Theme.t(8); verticalCenter: parent.verticalCenter }
            Title { width: parent.width; text: cap.label }
            Sub { width: parent.width; text: cap.value; visible: text !== "" }
        }
    }

    // round button: glass, white while on
    component Round: Tile {
        id: rb
        property string glyph: ""
        property string label: ""
        property bool on: false
        width: root.u; height: root.u
        Rectangle { anchors.fill: parent; radius: width / 2; color: "white"; opacity: rb.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
        Glyph { anchors.centerIn: parent; text: rb.glyph; size: Theme.t(19); color: rb.on ? "black" : "white" }
        // name on hover, like the dock's label
        Rectangle {
            visible: rb.containsMouse && rb.label !== ""
            anchors { bottom: parent.top; bottomMargin: Theme.t(6); horizontalCenter: parent.horizontalCenter }
            width: lt.implicitWidth + Theme.t(16); height: Theme.t(22); radius: Theme.t(8); z: 10
            color: Qt.rgba(0.16, 0.17, 0.18, 0.9); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
            Text { id: lt; anchors.centerIn: parent; text: rb.label; color: "white"; font { family: Theme.fontTahoe; pixelSize: Theme.t(12) } }
        }
    }

    // wide slider module: title, small glyph | thin track | big glyph [| extra button]
    component Slider: Tile {
        id: sl
        property string label: ""
        property real value: 0
        property string lo: ""
        property string hi: ""
        property bool dim: false
        property bool extra: false
        signal moved(real v)
        signal extraClicked()
        r: Theme.t(22)
        width: root.wAll; height: root.u
        cursorShape: Qt.ArrowCursor
        Title { x: Theme.t(16); y: Theme.t(10); text: sl.label }
        Glyph { id: loG; x: Theme.t(16); anchors.verticalCenter: track.verticalCenter; text: sl.lo; size: Theme.t(12); color: "white" }
        Glyph { id: hiG; anchors { right: sl.extra ? xb.left : parent.right; rightMargin: sl.extra ? Theme.t(10) : Theme.t(16); verticalCenter: track.verticalCenter }
            text: sl.hi; size: Theme.t(15); color: "white" }
        Rectangle {
            id: track
            anchors { left: loG.right; leftMargin: Theme.t(10); right: hiG.left; rightMargin: Theme.t(10) }
            y: Theme.t(40); height: Theme.t(6); radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.22)
            Rectangle { height: parent.height; radius: parent.radius; width: Math.max(height, parent.width * Math.max(0, Math.min(1, sl.value)))
                color: sl.dim ? Qt.rgba(1, 1, 1, 0.45) : "white"
                Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: 90 } } }
            MouseArea {
                id: drag
                anchors.fill: parent; anchors.margins: -Theme.t(10)
                cursorShape: Qt.PointingHandCursor
                function set(m) { sl.moved(Math.max(0, Math.min(1, (m.x - Theme.t(10)) / track.width))) }
                onPressed: m => set(m); onPositionChanged: m => { if (pressed) set(m) }
                onWheel: w => sl.moved(Math.max(0, Math.min(1, sl.value + (w.angleDelta.y > 0 ? 0.04 : -0.04))))
            }
        }
        MouseArea {
            id: xb
            visible: sl.extra
            anchors { right: parent.right; rightMargin: Theme.t(12); verticalCenter: track.verticalCenter }
            width: Theme.t(26); height: width; cursorShape: Qt.PointingHandCursor; hoverEnabled: true
            onClicked: sl.extraClicked()
            Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(1, 1, 1, xb.containsMouse ? 0.38 : 0.26) }
            Glyph { anchors.centerIn: parent; text: String.fromCodePoint(0xf04c3); size: Theme.t(13); color: "white" }
        }
    }

    // ---- output picker ----
    property bool pickOpen: false
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio && n.name !== "glory_eq")
    PwObjectTracker { objects: root.sinks }
    function sinkName(n) { return (n?.description || n?.nickname || n?.name || "Output").replace(/^Pro - /, "") }

    Column {
        id: col
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.t(2)
        spacing: root.g

        Row {
            spacing: root.g
            Column {
                spacing: root.g
                Capsule {
                    glyph: Net.kind === "ethernet" ? "\uf0e8" : Net.kind === "wifi" || Net.wifiOn ? "\uf1eb" : String.fromCodePoint(0xf05aa)
                    label: Net.kind === "ethernet" ? "Ethernet" : "Wi-Fi"
                    value: Net.kind === "ethernet" ? "Connected" : Net.kind === "wifi" ? Net.name : (Net.wifiOn ? "On" : "Off")
                    on: Net.kind !== "" || Net.wifiOn
                    onClicked: { if (Net.kind === "ethernet") Desk.pillState = "net"; else Net.toggleWifi() }
                    onPressAndHold: Desk.pillState = "net"
                }
                Capsule {
                    glyph: "\uf293"; label: "Bluetooth"; value: Net.btOn ? "On" : "Off"; on: Net.btOn
                    onClicked: Net.toggleBt(); onPressAndHold: Desk.pillState = "net"
                }
            }
            // Now Playing
            Tile {
                id: np
                width: root.w2; height: root.w2; r: Theme.t(26)
                cursorShape: Qt.ArrowCursor
                ClippingRectangle {
                    id: art
                    x: Theme.t(14); y: Theme.t(14); width: Theme.t(40); height: width; radius: Theme.t(9)
                    color: Qt.rgba(1, 1, 1, 0.16)
                    Image { anchors.fill: parent; source: Media.active ? Media.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(160, 160) }
                }
                Column {
                    anchors { left: parent.left; leftMargin: Theme.t(14); right: parent.right; rightMargin: Theme.t(14); top: art.bottom; topMargin: Theme.t(10) }
                    Title { width: parent.width; text: Media.active ? Media.title : "Not Playing" }
                    Sub { width: parent.width; text: Media.active ? Media.artist : ""; visible: text !== "" }
                }
                Row {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.t(12) }
                    spacing: Theme.t(14)
                    Repeater {
                        model: [{ g: "\uf04a", a: "prev" }, { g: Media.playing ? "\uf04c" : "\uf04b", a: "play" }, { g: "\uf04e", a: "next" }]
                        delegate: MouseArea {
                            required property var modelData
                            width: Theme.t(28); height: width; cursorShape: Qt.PointingHandCursor; enabled: Media.active
                            onClicked: modelData.a === "prev" ? Media.previous() : modelData.a === "next" ? Media.next() : Media.toggle()
                            Glyph { anchors.centerIn: parent; text: parent.modelData.g; size: Theme.t(parent.modelData.a === "play" ? 17 : 13)
                                color: Media.active ? "white" : Qt.rgba(1, 1, 1, 0.45) }
                        }
                    }
                }
            }
        }
        Row {
            spacing: root.g
            Capsule { glyph: "\uf0eb"; label: "Night Light"; value: NightLight.active ? Config.s.nightK + " K" : "Off"; on: NightLight.active; onClicked: NightLight.toggle() }
            Round { glyph: "\uf009"; label: "Overview"; onClicked: { root.done(); Desk.overviewOpen = true } }
            Round { glyph: "\uf108"; label: "Displays"; onClicked: Desk.pillState = "monitors" }
        }
        Row {
            spacing: root.g
            Round { glyph: "\uf0f4"; label: "Stay Awake"; on: Caffeine.on; onClicked: Caffeine.toggle() }
            Round { glyph: "\uf030"; label: "Screenshot"; onClicked: { root.done(); Quickshell.execDetached(["sh", Quickshell.shellPath("scripts/shot.sh")]) } }
            Capsule { glyph: "\uf186"; label: "Focus"; value: Desk.dnd ? "Do Not Disturb" : ""; on: Desk.dnd; onClicked: Desk.setDnd(!Desk.dnd) }
        }
        Slider {
            label: "Display"; lo: "\uf185"; hi: "\uf185"; value: Brightness.value; dim: !Brightness.available
            onMoved: v => Brightness.set(v)
        }
        Slider {
            label: "Sound"; lo: "\uf026"; hi: "\uf028"; value: Audio.muted ? 0 : Audio.volume; extra: true
            onMoved: v => { if (Audio.muted) Audio.toggleMute(); Audio.set(v) }
            onExtraClicked: root.pickOpen = !root.pickOpen
        }
        // outputs (the AirPlay-style button on Sound)
        Tile {
            visible: root.pickOpen
            width: root.wAll; height: pick.implicitHeight + Theme.t(16); r: Theme.t(22)
            cursorShape: Qt.ArrowCursor
            Column {
                id: pick
                x: Theme.t(8); y: Theme.t(8); width: parent.width - Theme.t(16)
                Repeater {
                    model: root.sinks
                    delegate: MouseArea {
                        required property var modelData
                        readonly property bool cur: modelData.id === Audio.sink?.id
                        width: pick.width; height: Theme.t(30); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { Audio.setSink(modelData); root.pickOpen = false }
                        Rectangle { anchors.fill: parent; radius: Theme.t(8); color: parent.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent" }
                        Rectangle { x: Theme.t(8); anchors.verticalCenter: parent.verticalCenter; width: Theme.t(20); height: width; radius: width / 2
                            color: parent.cur ? root.blue : Qt.rgba(1, 1, 1, 0.2)
                            Glyph { anchors.centerIn: parent; text: String.fromCodePoint(0xf04c3); size: Theme.t(10); color: "white" } }
                        Text { x: Theme.t(36); anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.t(44); elide: Text.ElideRight
                            text: root.sinkName(modelData); color: "white"; font { family: Theme.fontTahoe; pixelSize: Theme.t(13) } }
                    }
                }
            }
        }
        // Edit Controls
        MouseArea {
            id: edit
            anchors.horizontalCenter: parent.horizontalCenter
            width: et.implicitWidth + Theme.t(20); height: Theme.t(22)
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: Desk.pillState = "settings"
            TahoeGlass { radius: height / 2; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.appear; active: edit.containsMouse
                backdrop: snap.hasContent ? backdrop : null; backK: root.backK }
            Text { id: et; anchors.centerIn: parent; text: "Edit Controls"; color: "white"; font { family: Theme.fontTahoe; pixelSize: Theme.t(12) } }
        }
    }
}
