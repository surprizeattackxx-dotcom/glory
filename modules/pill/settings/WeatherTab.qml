import QtQuick
import Quickshell.Io
import qs.core
import qs.services

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    property var places: []
    Process {
        id: geo
        property string q: ""
        command: ["curl", "-s", "-A", "Mozilla/5.0", "--max-time", "8", "https://geocoding-api.open-meteo.com/v1/search?count=6&language=en&format=json&name=" + encodeURIComponent(q)]
        stdout: StdioCollector {
            onStreamFinished: {
                try { tab.places = (JSON.parse(text).results ?? []).map(r => ({ name: r.name, where: [r.admin1, r.country].filter(x => x).join(", "), lat: r.latitude, lon: r.longitude })) }
                catch (e) { tab.places = [] }
            }
        }
    }

    SettingGroup {
        title: "Location"
        SettingRow {
            label: Config.s.place
            hint: Config.s.lat.toFixed(2) + ", " + Config.s.lon.toFixed(2) + (Stats.hasWeather ? "  ·  now " + Math.round(Stats.tempF) + Stats.unit + " " + Stats.weatherText(Stats.code).toLowerCase() : "")
            Row {
                spacing: Theme.px(6)
                SettingField {
                    id: city
                    placeholder: "search a city"
                    onAccepted: { geo.q = text; geo.running = true }
                    onEscaped: tab.escaped()
                }
                SettingBtn { label: "Find"; anchors.verticalCenter: parent.verticalCenter; onClicked: { geo.q = city.text; geo.running = true } }
            }
        }
        Repeater {
            model: tab.places
            delegate: MouseArea {
                id: pl
                required property var modelData
                width: parent.width; height: Theme.px(36)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { Config.s.place = modelData.name; Config.s.lat = modelData.lat; Config.s.lon = modelData.lon; tab.places = []; city.text = "" }
                Rectangle { anchors.fill: parent; radius: Theme.px(9); color: pl.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.03) }
                Text { anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                    text: pl.modelData.name + "   " + pl.modelData.where; color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            }
        }
    }

    SettingGroup {
        title: "Units"
        SettingChoice { label: "Temperature"; key: "fahrenheit"; options: [{ v: true, t: "°F" }, { v: false, t: "°C" }] }
    }
}
