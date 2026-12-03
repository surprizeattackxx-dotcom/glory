import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Hover card for the weather chip on the right island: current conditions, feels-like,
// humidity, wind, hi/lo, and a 3-day forecast.
PopupWindow {
    id: wxCard
    required property Item fallbackAnchor
    property Item anchorItem: null
    visible: false
    anchor.item: anchorItem ?? fallbackAnchor
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.margins.top: -Theme.px(12)
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: Theme.px(270)
    implicitHeight: wxCol.implicitHeight + Theme.px(28)
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: Theme.panelRadius
        color: Theme.pitchOpen
        border.width: Theme.pillEdgeW
        border.color: Theme.pillEdge
        clip: true

        HoloHud { brackets: false; intensity: 0.5 }

        Column {
            id: wxCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(14) }
            spacing: Theme.px(10)

            // ---- Header: location + condition ----
            Row {
                width: parent.width
                Text {
                    text: (Config.s.place || "Weather").toUpperCase()
                    color: Theme.primary
                    font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1.5) }
                }
                Item { width: Math.max(Theme.px(8), parent.width - placeW.width - condT.implicitWidth); height: 1; property real widthRef: 0 }
                Text {
                    id: placeW; visible: false
                    text: (Config.s.place || "Weather").toUpperCase()
                    font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1.5) }
                }
                Text {
                    id: condT
                    text: Stats.weatherText(Stats.code)
                    color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                }
            }

            // ---- Hero: WeatherArt + big temp + hi/lo ----
            Row {
                width: parent.width
                spacing: Theme.px(14)
                WeatherArt {
                    width: Theme.px(52); height: Theme.px(44)
                    code: Stats.code; day: Stats.isDay
                    anchors.verticalCenter: parent.verticalCenter
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(2)
                    Text {
                        text: Math.round(Stats.tempF) + Stats.unit
                        color: Theme.pillText
                        font { family: Theme.fontDisplay; pixelSize: Theme.px(32); weight: Font.Light }
                    }
                    Text {
                        text: "Feels " + Math.round(Stats.feelsF) + "°  ·  " + Math.round(Stats.hiF) + "° / " + Math.round(Stats.loF) + "°"
                        color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                    }
                }
            }

            // ---- Humidity & Wind ----
            Row {
                visible: Stats.humidity >= 0 || !isNaN(Stats.wind)
                width: parent.width
                spacing: Theme.px(8)
                Rectangle {
                    width: (parent.width - Theme.px(8)) / 2; height: Theme.px(28); radius: Theme.px(8)
                    color: Theme.pitchCard
                    Row {
                        anchors.centerIn: parent; spacing: Theme.px(6)
                        Glyph { text: "\uf043"; size: Theme.px(10); color: Theme.secondary; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: (Stats.humidity >= 0 ? Stats.humidity + "%" : "--"); color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                            font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Medium } }
                    }
                }
                Rectangle {
                    width: (parent.width - Theme.px(8)) / 2; height: Theme.px(28); radius: Theme.px(8)
                    color: Theme.pitchCard
                    Row {
                        anchors.centerIn: parent; spacing: Theme.px(6)
                        Glyph { text: "\uf72e"; size: Theme.px(10); color: Theme.tertiary; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: (!isNaN(Stats.wind) ? Math.round(Stats.wind) + " " + Stats.windUnit : "--"); color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                            font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Medium } }
                    }
                }
            }

            // ---- 3-day forecast ----
            Row {
                visible: Stats.forecast.length > 0
                width: parent.width
                spacing: Theme.px(6)
                Repeater {
                    model: Stats.forecast
                    delegate: Rectangle {
                        required property var modelData
                        width: (wxCol.width - Theme.px(12)) / 3
                        height: Theme.px(56)
                        radius: Theme.px(9)
                        color: Theme.pitchCard
                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.px(2)
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.day
                                color: Theme.pillDim
                                font { family: Theme.fontMono; pixelSize: Theme.px(9.5); weight: Font.Bold }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Stats.weatherGlyph(modelData.code, true)
                                color: Theme.primary
                                font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.hi + "°/" + modelData.lo + "°"
                                color: Theme.pillText
                                font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                            }
                        }
                    }
                }
            }
        }
    }
}
