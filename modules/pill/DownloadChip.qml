import QtQuick
import qs.core
import qs.components
import qs.services

// A Steam download as a small capsule beside the clock: ring + speed. Hover for the game, percent and time left.
// left click: open Steam's downloads page
MouseArea {
    id: chip
    readonly property var d: Steam.top ?? ({ name: "", phase: "download", got: 0, total: 1, speed: 0, eta: -1 })
    readonly property bool installing: d.phase === "install"
    width: row.implicitWidth + Theme.px(16)
    height: Theme.px(24)
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true
    onClicked: Steam.open()

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, chip.containsMouse ? 0.26 : 0.16)
        clip: true
        Behavior on color { ColorAnimation { duration: 300 } }
        Rectangle {                                      // progress line along the bottom
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: parent.radius * 0.6 }
            height: Theme.px(2); radius: 1; opacity: 0.8; color: Theme.primary
            width: (parent.width - parent.radius * 1.2) * Steam.frac
            Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        }
        Rectangle {                                      // sweep of light
            id: sweep
            width: parent.width * 0.45; height: parent.height; opacity: 0.16
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.5; color: "white" } GradientStop { position: 1; color: "transparent" } }
            NumberAnimation on x { running: true; from: -sweep.width; to: bg.width; duration: 2400; loops: Animation.Infinite; easing.type: Easing.InOutSine }
        }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.px(6)
        Item {
            width: Theme.px(13); height: width; anchors.verticalCenter: parent.verticalCenter
            WavyProgress {
                anchors.fill: parent; progress: Steam.frac
                stroke: Theme.px(1.8); amp: Theme.px(0.9); waves: 6; moving: true; fill: Theme.primary
            }
            Glyph { anchors.centerIn: parent; text: "\uf019"; size: Theme.px(6); color: Theme.primary }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: chip.containsMouse
                ? chip.d.name + "  ·  " + Math.round(Steam.frac * 100) + "%" + (chip.d.eta >= 0 ? "  ·  " + Steam.eta(chip.d.eta) : "")
                : chip.installing ? "Installing" : Steam.rate(chip.d.speed)
            color: Theme.pillText
            font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold }
        }
        Text {
            visible: Steam.items.length > 1
            anchors.verticalCenter: parent.verticalCenter
            text: "+" + (Steam.items.length - 1); color: Theme.pillDim
            font { family: Theme.fontMono; pixelSize: Theme.px(10) }
        }
    }
}
