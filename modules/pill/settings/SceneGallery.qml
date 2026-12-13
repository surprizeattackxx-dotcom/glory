import QtQuick
import qs.core
import qs.services

// Settings: the ASCII screensaver scene picker. A live preview of the scene under the pointer (or the chosen one), then tiles grouped by
// how a scene behaves. It carries label/hint so Settings search finds it like any other row.
Column {
    id: g
    property string label: "ASCII scene"
    property string hint: "Mix changes scene every few minutes. Hover a tile to preview it, click to use it"
    property string key: "screensaverScene"
    function flash() {}

    width: parent ? parent.width : 0
    spacing: Theme.px(8)
    topPadding: Theme.px(6)
    bottomPadding: Theme.px(8)

    readonly property string current: Config.s[key] ?? "mix"
    property string hovered: ""
    property int mixIdx: 0
    readonly property var names: AsciiArt.names
    readonly property var fullNames: names.filter(n => AsciiArt.scenes[n].full)
    readonly property var driftNames: names.filter(n => !AsciiArt.scenes[n].full)
    // what the preview shows: the hovered tile, else the saved choice; Mix steps through the scenes
    readonly property string shown: {
        const w = hovered !== "" ? hovered : current
        return w === "mix" || !AsciiArt.scenes[w] ? names[mixIdx % names.length] : w
    }
    property var inst: null
    property string frameText: ""
    property int frameNo: 0
    function load() { inst = AsciiArt.fresh(shown); if (inst.init) inst.init(); frameNo = 0; frameText = inst.frame(0) }
    onShownChanged: load()
    Component.onCompleted: load()

    Timer {
        interval: g.inst ? Math.round(1000 / g.inst.fps) : 100
        running: g.visible && g.inst !== null
        repeat: true
        onTriggered: { g.frameNo++; g.frameText = g.inst.frame(g.frameNo) }
    }
    Timer { interval: 6000; running: g.visible && (g.hovered === "mix" || (g.hovered === "" && g.current === "mix")); repeat: true; onTriggered: g.mixIdx++ }

    Column {
        x: Theme.px(10); width: parent.width - Theme.px(20)
        Text { text: g.label; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium } }
        Text { width: parent.width; text: g.hint; color: Theme.pillDim; wrapMode: Text.WordWrap; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
    }

    Rectangle {
        id: box
        x: Theme.px(4); width: parent.width - Theme.px(8); height: Theme.px(190)
        radius: Theme.px(10); clip: true
        color: Qt.rgba(0, 0, 0, 0.6)
        border.width: 1; border.color: Theme.wash(0.08)
        TextMetrics { id: tm; font { family: Theme.fontMono; pixelSize: 100 } text: "M" }
        readonly property real fit: g.inst ? 100 * Math.min(width * 0.94 / (g.inst.cols * tm.advanceWidth), height * 0.88 / (g.inst.rows * tm.height)) : 8
        Text {
            anchors.centerIn: parent
            text: g.frameText; textFormat: Text.PlainText
            color: Theme.primary; opacity: 0.92; lineHeight: 1.0
            font { family: Theme.fontMono; pixelSize: Math.max(5, Math.round(box.fit)) }
        }
    }
    Row {
        x: Theme.px(10)
        spacing: Theme.px(8)
        Text { text: AsciiArt.titles[g.shown] ?? g.shown; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold } }
        Text {
            text: g.inst ? (g.inst.full ? "fills the screen behind the clock" : "drifts around the screen like the clock") : ""
            color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) }
        }
    }

    component Tile: MouseArea {
        id: tl
        required property string v
        required property string t
        property string sub: ""
        readonly property bool active: g.current === v
        height: Theme.px(28)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: Config.s[g.key] = v
        onContainsMouseChanged: { if (containsMouse) g.hovered = v; else if (g.hovered === v) g.hovered = "" }
        Rectangle {
            anchors.fill: parent; radius: Theme.px(8)
            color: tl.active ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.14) : Theme.wash(tl.containsMouse ? 0.08 : 0.04)
            border.width: tl.active ? Theme.px(1.5) : 1
            border.color: tl.active ? Theme.primary : Theme.wash(0.08)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Text {
            anchors { left: parent.left; leftMargin: Theme.px(9); verticalCenter: parent.verticalCenter }
            text: tl.t; color: tl.active ? Theme.primary : Theme.pillText; elide: Text.ElideRight; width: Math.min(implicitWidth, parent.width - Theme.px(14))
            font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: tl.active ? Font.Bold : Font.Medium }
        }
        Text {
            anchors { right: parent.right; rightMargin: Theme.px(9); verticalCenter: parent.verticalCenter }
            text: tl.sub; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(8.5) }
        }
    }

    Tile { x: Theme.px(4); width: parent.width - Theme.px(8); v: "mix"; t: "Mix"; sub: "a new scene every few minutes" }

    Text { text: "FILLS THE SCREEN"; leftPadding: Theme.px(8); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Bold; letterSpacing: Theme.px(1.6) } }
    Grid {
        x: Theme.px(4); width: parent.width - Theme.px(8)
        columns: 4; columnSpacing: Theme.px(6); rowSpacing: Theme.px(6)
        Repeater {
            model: g.fullNames
            delegate: Tile { required property string modelData; v: modelData; t: AsciiArt.titles[modelData] ?? modelData; width: (parent.width - Theme.px(18)) / 4 }
        }
    }

    Text { text: "DRIFTS AROUND"; leftPadding: Theme.px(8); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Bold; letterSpacing: Theme.px(1.6) } }
    Grid {
        x: Theme.px(4); width: parent.width - Theme.px(8)
        columns: 4; columnSpacing: Theme.px(6); rowSpacing: Theme.px(6)
        Repeater {
            model: g.driftNames
            delegate: Tile { required property string modelData; v: modelData; t: AsciiArt.titles[modelData] ?? modelData; width: (parent.width - Theme.px(18)) / 4 }
        }
    }
}
