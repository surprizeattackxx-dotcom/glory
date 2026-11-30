import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Hover card for the stats module: full numbers, temps, RAM, sparklines, weather.
PopupWindow {
    id: statsCard
    required property Item fallbackAnchor
    property Item anchorItem: null
    visible: false
    anchor.item: anchorItem ?? fallbackAnchor
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.margins.top: -Theme.px(12)
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: Theme.px(280)
    implicitHeight: statsCol.implicitHeight + Theme.px(28)
    color: "transparent"

    component Line: Item {
        property string k: ""
        property string v: ""
        property real frac: -1
        property color tint: Theme.pillText
        width: statsCol.width; height: frac >= 0 ? Theme.px(30) : Theme.px(18)
        Text { text: parent.k; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
        Text { anchors.right: parent.right; text: parent.v; color: parent.tint; font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium } }
        Rectangle {
            visible: parent.frac >= 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Theme.px(6) }
            height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.10)
            Rectangle {
                height: parent.height; radius: 2
                width: parent.width * Math.max(0, Math.min(1, parent.parent.frac))
                color: parent.parent.tint
                Behavior on width { NumberAnimation { duration: 300 } }
            }
        }
    }
    function heat(t) { return t >= 85 ? Theme.error : t >= 72 ? Theme.warn : Theme.pillText }

    Rectangle {
        anchors.fill: parent
        radius: Theme.skin === "block" ? Theme.px(10) : Theme.px(16)
        color: Theme.pitch
        border.width: Theme.pillEdgeW; border.color: Theme.pillEdge
        Column {
            id: statsCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(14) }
            spacing: Theme.px(4)
            Line { k: "CPU  " + Math.round(Stats.cpuTemp) + "°C"; v: Math.round(Stats.cpu * 100) + "%"; frac: Stats.cpu; tint: statsCard.heat(Stats.cpuTemp) }
            Sparkline { width: parent.width; height: Theme.px(22); values: Stats.cpuHist; max: 1; color: statsCard.heat(Stats.cpuTemp) === Theme.pillText ? Theme.primary : statsCard.heat(Stats.cpuTemp) }
            Line { k: "GPU  " + Math.round(Stats.gpuTemp) + "°C"; v: Math.round(Stats.gpu * 100) + "%"; frac: Stats.gpu; tint: statsCard.heat(Stats.gpuTemp) }
            Sparkline { width: parent.width; height: Theme.px(22); values: Stats.gpuHist; max: 1; color: statsCard.heat(Stats.gpuTemp) === Theme.pillText ? Theme.primary : statsCard.heat(Stats.gpuTemp) }
            Line { k: "VRAM"; v: (Stats.vramUsed / 1024).toFixed(1) + " / " + (Stats.vramTotal / 1024).toFixed(0) + " GB"; frac: Stats.vram
                tint: Stats.vram >= 0.9 ? Theme.error : Stats.vram >= 0.75 ? Theme.warn : Theme.pillText }
            Line { k: "RAM"; v: Stats.ramUsedGb.toFixed(1) + " / " + Stats.ramTotalGb.toFixed(0) + " GB"; frac: Stats.ram }
            Line { k: "NET  ↓ " + Stats.fmtRate(Stats.down) + "/s"; v: "↑ " + Stats.fmtRate(Stats.up) + "/s" }
            Item {
                width: parent.width; height: Theme.px(24)
                Sparkline { anchors.fill: parent; values: Stats.downHist; color: Theme.primary }
                Sparkline { anchors.fill: parent; values: Stats.upHist; max: Math.max(1, ...Stats.downHist, ...Stats.upHist); color: Theme.pillDim; lineWidth: 1 }
            }
            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
            Item {
                visible: Stats.hasWeather
                width: parent.width; height: Theme.px(60)
                WeatherArt { id: wart; anchors.verticalCenter: parent.verticalCenter; code: Stats.code; day: Stats.isDay }
                Column {
                    anchors { left: wart.right; leftMargin: Theme.px(10); right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(2)
                    Text { text: Math.round(Stats.tempF) + Stats.unit + "  " + Stats.weatherText(Stats.code); color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
                    Text { text: Stats.place + "  ·  feels " + Math.round(Stats.feelsF) + "°"; color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    Text { text: "H " + Math.round(Stats.hiF) + "°   L " + Math.round(Stats.loF) + "°"; color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                }
            }
        }
    }
}
