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
        title: "Calendar"
        SettingChoice { label: "Source"; hint: Cal.viaNoctalia ? (Cal.noctaliaOk ? "Noctalia's calendar: " + Cal.events.length + " events. Its reminders show in the notification island" : (Cal.error || "waiting…")) : "A feed link (Google: secret address in iCal format)"; key: "calSource"
            options: [{ v: "google", t: "Google account" }, { v: "ical", t: "iCal links" }] }
        // ---- Google account (scripts/gcal.py): your own OAuth client, then every calendar ticked in Google Calendar ----
        SettingRow {
            visible: Cal.wantsGoogle
            label: GoogleCal.connected ? "Google: connected" + (GoogleCal.email ? " as " + GoogleCal.email : "") : "Google: not connected"
            hint: GoogleCal.message || (GoogleCal.connected ? Cal.feeds.length + " calendars  ·  " + Cal.events.length + " events loaded. Read-only." : (GoogleCal.clientSet && GoogleCal.secretSet ? "Press Connect and approve in the browser" : "First make your own Google client: see the steps below"))
            Row {
                spacing: Theme.px(6)
                SettingBtn { visible: GoogleCal.clientSet && GoogleCal.secretSet; label: GoogleCal.busy ? "Try again" : (GoogleCal.connected ? "Reconnect" : "Connect"); onClicked: GoogleCal.connect() }
                SettingBtn { visible: GoogleCal.busy; label: "Cancel"; onClicked: GoogleCal.cancel() }
                SettingBtn { visible: GoogleCal.connected; label: "Disconnect"; tint: Theme.error; onClicked: GoogleCal.disconnect() }
            }
        }
        SettingRow {
            visible: Cal.wantsGoogle
            label: "Client ID"; hint: GoogleCal.clientSet ? "saved (not shown)" : "from Google Cloud: Credentials › your Desktop client"
            SettingField { id: gidF; width: Theme.px(260); placeholder: GoogleCal.clientSet ? "••••••••  (type to replace)" : "paste the client ID, enter"
                onAccepted: { GoogleCal.setClient(text, ""); text = "" } onEscaped: tab.escaped() }
        }
        SettingRow {
            visible: Cal.wantsGoogle
            label: "Client secret"; hint: GoogleCal.secretSet ? "saved (not shown)" : "the secret next to it. Press Enter after pasting"
            SettingField { id: gsecF; width: Theme.px(260); echoMode: TextInput.Password; placeholder: GoogleCal.secretSet ? "••••••••  (type to replace)" : "paste the client secret, enter"
                onAccepted: { GoogleCal.setClient("", text); text = "" } onEscaped: tab.escaped() }
        }
        SettingRow {
            visible: Cal.wantsGoogle
            label: "Setting it up (once, about 8 minutes)"
            hint: "1 Google Cloud console › new project (any name)   2 APIs & Services › Library › Google Calendar API › Enable   3 OAuth consent screen › External › app name GLORY, your email › then Publish app (so the sign-in doesn't expire every week)   4 Credentials › Create credentials › OAuth client ID › Desktop app › copy the ID and secret into the fields above. Full steps: docs/google-calendar-setup.md"
            SettingBtn { label: "Open console"; onClicked: GoogleCal.openConsole() }
        }
        SettingRow {
            visible: !Cal.viaNoctalia && !Cal.wantsGoogle
            label: Cal.sources.length > 1 ? "Add another calendar" : "iCal link"
            hint: Cal.hasSource ? (Cal.error ? Cal.error : Cal.sources.length + (Cal.sources.length === 1 ? " calendar, " : " calendars, ") + Cal.events.length + " events loaded. Paste another link and press Enter to add it") : "Google Calendar → Settings → your calendar → Secret address in iCal format"
            SettingField {
                id: icsF
                width: Theme.px(260)
                placeholder: "paste the link, enter"
                onAccepted: { const t = text.trim(); if (t && Cal.sources.indexOf(t) < 0) Config.s.calIcs = Cal.sources.concat([t]).join(" "); text = ""; Cal.refresh() }
                onEscaped: tab.escaped()
            }
        }
        Repeater { model: Cal.viaNoctalia ? [] : Cal.feeds; delegate: SettingCalendar {} }
        SettingBtn { visible: !Cal.viaNoctalia && !Cal.wantsGoogle && Cal.hasSource; label: Cal.sources.length > 1 ? "Remove all calendars" : "Remove the calendar"; tint: Theme.error; onClicked: { Config.s.calIcs = "" } }
        SettingChoice { visible: !Cal.viaNoctalia; label: "Remind me"; hint: "A pill reminder before an event starts"; key: "calRemindMin"
            options: [{ v: 0, t: "Off" }, { v: 5, t: "5m" }, { v: 10, t: "10m" }, { v: 15, t: "15m" }, { v: 30, t: "30m" }] }
        SettingToggle { label: "Week starts on Monday"; key: "weekMon" }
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
