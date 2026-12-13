pragma Singleton
import QtQuick
import Quickshell
import qs.core
import "ascii/index.js" as Library

// ASCII art for the screensaver. One shared frame (every monitor shows the same text), computed only while the screensaver is up.
// A scene is { full, cols, rows, fps, init(), frame(n) -> string }.
//   full  = fills the screen behind the clock (rain, life, aurora); otherwise a block that drifts around like the clock.
// Every scene lives in its own file under services/ascii/ (helpers in h.js, the list in index.js). Everything is procedural or tiny
// hand-made frames, so there is nothing to ship and it never repeats exactly.
Singleton {
    id: root
    property bool running: false                       // set by Screensaver while it is active
    property string name: "donut"
    property string text: ""
    property int frameNo: 0
    readonly property var scene: scenes[name] ?? scenes.donut
    readonly property var scenes: Library.build()
    readonly property bool full: scene.full === true
    readonly property int cols: scene.cols
    readonly property int rows: scene.rows
    readonly property var names: Object.keys(scenes)
    readonly property var titles: Library.titles()
    readonly property string pick: Config.s.screensaverScene

    function start(n) {
        name = scenes[n] ? n : names[0]
        if (scene.init) scene.init()
        frameNo = 0; text = scene.frame(0)
    }
    function begin() { start(pick !== "mix" && scenes[pick] ? pick : names[Math.floor(Math.random() * names.length)]) }
    function fresh(n) { return Library.build()[n] }                                // a private instance (the settings preview), separate from the running one
    function show(n) { if (scenes[n]) start(n) }                                   // test hook, does not touch the saved setting
    function advance() { const others = names.filter(n => n !== name); start(others[Math.floor(Math.random() * others.length)]) }
    onRunningChanged: if (running) begin()
    onPickChanged: if (running) begin()

    Timer {
        interval: Math.round(1000 / root.scene.fps)
        running: root.running
        repeat: true
        onTriggered: { root.frameNo++; root.text = root.scene.frame(root.frameNo) }
    }
    // a "mix" changes scene now and then (nothing sits on the panel for hours)
    Timer { interval: 150000; running: root.running && root.pick === "mix"; repeat: true; onTriggered: root.advance() }
}
