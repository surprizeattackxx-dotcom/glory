import QtQuick
import qs.core
import qs.services

// The screensaver's ASCII art (services/AsciiArt.qml). A full-screen scene sits dim behind the clock; a block scene drifts slowly
// around the screen like the clock does, so nothing stays in one place.
Item {
    id: art
    property bool running: false
    readonly property bool full: AsciiArt.full

    TextMetrics { id: tm; font { family: Theme.fontMono; pixelSize: 100 } text: "M" }
    // the text is sized to fit the screen: a full scene fills it, a block takes at most about half
    readonly property real fit: 100 * Math.min(width * (full ? 0.97 : 0.5) / (AsciiArt.cols * tm.advanceWidth),
                                               height * (full ? 0.97 : 0.55) / (AsciiArt.rows * tm.height))
    readonly property int px: Math.max(8, Math.round(full ? fit : Math.min(fit, Theme.px(56))))

    property real t: 0
    NumberAnimation on t { from: 0; to: Math.PI * 2; duration: 330000; loops: Animation.Infinite; running: art.running }

    Text {
        id: txt
        text: AsciiArt.text
        textFormat: Text.PlainText
        color: Theme.primary
        opacity: art.full ? 0.4 : 0.85
        lineHeight: 1.0
        font { family: Theme.fontMono; pixelSize: art.px }
        x: art.full ? (art.width - width) / 2 : (art.width - width) / 2 + Math.sin(art.t * 2 + 1.1) * (art.width - width) * 0.4
        y: art.full ? (art.height - height) / 2 : (art.height - height) / 2 + Math.cos(art.t * 3 + 0.5) * (art.height - height) * 0.38
    }
}
