import QtQuick
import qs.core
import qs.components
import "settings"

// Settings state of the pill: tab rail on the left, live controls on the right.
// Everything saves instantly to ~/.config/glory/settings.json (core/Config.qml).
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(860)
    implicitHeight: Theme.px(600)
    onActiveChanged: if (active) {
        // a seed ending in "|" jumps to the first match straight away: pill settingsFind "lyrics|"
        const seed = Desk.settingsSeed, go = seed.endsWith("|")
        query = go ? seed.slice(0, -1) : seed; Desk.settingsSeed = ""
        forceActiveFocus()
        Qt.callLater(() => { rebuild(); if (go) Qt.callLater(() => jump(hits[0])) })
    }

    // ---- search: every setting of every tab, found by label, hint, section or tab name ----
    property string query: ""
    property int sel: 0
    property var index: []
    readonly property bool searching: query !== ""
    function rebuild() {
        const out = []
        const roots = [genT, lookT, pillT, modsT, ccT, spotT, wallT, agentT, calwT, actT, mimeT, tplT, aboutT]
        function walk(node, tabIdx, sec) {
            for (const c of node.children) {
                if (c.title !== undefined && typeof c.title === "string" && c.label === undefined) {
                    walk(c, tabIdx, c.title)
                } else if (c.label !== undefined && c.hint !== undefined) {
                    out.push({ tab: tabIdx, label: c.label, hint: c.hint, sec: sec, item: c })
                } else if (c.text !== undefined && typeof c.text === "string" && c.label === undefined) {
                    sec = c.text
                } else if (c.children && c.children.length > 0 && c.label === undefined) {
                    walk(c, tabIdx, sec)
                }
            }
        }
        for (let t = 0; t < roots.length; t++) walk(roots[t], t, "")
        index = out
    }
    readonly property var hits: {
        const words = query.toLowerCase().split(/\s+/).filter(w => w)
        if (!words.length) return []
        return index.filter(r => { const hay = (r.label + " " + r.hint + " " + r.sec + " " + tabs[r.tab].name).toLowerCase(); return words.every(w => hay.includes(w)) })
            .sort((a, b) => (b.label.toLowerCase().startsWith(words[0]) - a.label.toLowerCase().startsWith(words[0])) || a.tab - b.tab).slice(0, 40)
    }
    onHitsChanged: sel = 0
    function jump(r) {
        if (!r) return
        query = ""
        Desk.settingsTab = r.tab
        pending = r.item
        jumpT.restart()
    }
    // let the new tab lay out before measuring where the row is
    property var pending: null
    Timer { id: jumpT; interval: 80
        onTriggered: {
            const it = root.pending; if (!it) return
            const y = body.mapFromItem(it, 0, 0).y
            page.contentY = Math.max(0, Math.min(page.contentHeight - page.height, y - page.height * 0.35))
            it.flash(); root.pending = null
        } }

    Keys.onEscapePressed: { if (query) query = ""; else done() }
    Keys.onPressed: e => {
        if (searching && e.key === Qt.Key_Down) { sel = Math.min(hits.length - 1, sel + 1); e.accepted = true; return }
        if (searching && e.key === Qt.Key_Up) { sel = Math.max(0, sel - 1); e.accepted = true; return }
        if (searching && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { jump(hits[sel]); e.accepted = true; return }
        if (e.key === Qt.Key_Backspace && query) { query = query.slice(0, -1); e.accepted = true; return }
        if (!(e.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && e.text.length === 1 && /[\w\-. ]/.test(e.text) && !(e.text === " " && !query)) { query += e.text; e.accepted = true; return }
        if (e.key === Qt.Key_Tab || e.key === Qt.Key_Down && (e.modifiers & Qt.ControlModifier)) { Desk.settingsTab = (Desk.settingsTab + 1) % tabs.length; e.accepted = true }
        else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Up && (e.modifiers & Qt.ControlModifier)) { Desk.settingsTab = (Desk.settingsTab + tabs.length - 1) % tabs.length; e.accepted = true }
    }

    // `gap: true` draws a divider above the tab (groups: system · the pill and its panels · the agent and daily life · the rest)
    readonly property var tabs: [
        { name: "General", glyph: "\uf013" },
        { name: "Look", glyph: "\uf1fc" },
        { name: "Pill & Islands", glyph: "\uf2d0", gap: true },
        { name: "Modules", glyph: "\uf009" },
        { name: "Control Center", glyph: "\uf1de" },
        { name: "Spotlight", glyph: "\uf002" },
        { name: "Wallpaper", glyph: "\uf03e" },
        { name: "Desktop Agent", glyph: "\uf27a", gap: true },
        { name: "Calendar & Weather", glyph: "\uf133" },
        { name: "Activities", glyph: "\uf253" },
        { name: "Defaults", glyph: "\uf15b", gap: true },
        { name: "Templates", glyph: "\uf5c3" },
        { name: "About", glyph: "\uf05a" }
    ]
    // how many settings each tab holds (from the search index), shown beside the page title
    function countOf(t) { return index.filter(r => r.tab === t).length }
    Connections { target: Desk; function onSettingsTabChanged() { page.contentY = 0 } }

    // ---- layout -----------------------------------------------------------
    // a firmer backing so rows stay readable over a glass skin and whatever window sits behind
    Rectangle {
        visible: Config.s.settingsSolid
        anchors.fill: parent; radius: Theme.panelRadius
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.96)
    }
    Rectangle {
        id: rail
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Theme.px(10) }
        width: Theme.px(196)
        radius: Theme.px(14)
        color: Theme.pitchCard

        Column {
            anchors { fill: parent; margins: Theme.px(10) }
            spacing: Theme.px(2)
            Item {
                width: parent.width; height: Theme.px(38)
                Text { anchors { left: parent.left; leftMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                    text: "Settings"; color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
            }
            Repeater {
                model: root.tabs
                delegate: MouseArea {
                    id: tb
                    required property var modelData
                    required property int index
                    readonly property bool on: Desk.settingsTab === index
                    readonly property real gapH: modelData.gap ? Theme.px(12) : 0
                    width: parent.width; height: Theme.px(32) + gapH
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Desk.settingsTab = index
                    Rectangle { visible: tb.modelData.gap === true; x: Theme.px(8); y: Theme.px(6); width: parent.width - Theme.px(16); height: 1; color: Theme.wash(0.10) }
                    Item {
                        y: tb.gapH; width: parent.width; height: Theme.px(32)
                        Rectangle {
                            anchors.fill: parent; radius: Theme.px(11)
                            color: tb.on ? Theme.primary : tb.containsMouse ? Theme.wash(0.06) : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                        Row {
                            anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                            spacing: Theme.px(10)
                            Glyph { text: tb.modelData.glyph; size: Theme.px(12); width: Theme.px(16); color: tb.on ? Theme.pitchBase : Theme.pillDim
                                anchors.verticalCenter: parent.verticalCenter }
                            Text { text: tb.modelData.name; color: tb.on ? Theme.pitchBase : Theme.pillDim
                                anchors.verticalCenter: parent.verticalCenter
                                font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: tb.on ? Font.Bold : Font.Normal } }
                        }
                    }
                }
            }
        }
        Text {
            anchors { left: parent.left; bottom: parent.bottom; margins: Theme.px(16) }
            text: "saved as you go\nesc closes"
            color: Theme.pillDim; lineHeight: 1.2
            font { family: Theme.fontMono; pixelSize: Theme.px(9) }
        }
    }

    Flickable {
        id: page
        anchors { left: rail.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: Theme.px(10); leftMargin: Theme.px(14) }
        contentHeight: body.implicitHeight + Theme.px(10)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Behavior on contentY { NumberAnimation { duration: 120 } }

        Column {
            id: body
            width: page.width - Theme.px(6)
            spacing: Theme.px(2)

            // search box: type anywhere to fill it
            Rectangle {
                width: parent.width; height: Theme.px(34); radius: Theme.px(10)
                color: Theme.pitchCard; border.width: 1; border.color: root.searching ? Theme.primary : Theme.wash(0.08)
                Row { anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter } spacing: Theme.px(8)
                    Glyph { text: "\uf002"; size: Theme.px(11); color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: root.query || "search settings"; color: root.query ? Theme.pillText : Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
                        font { family: Theme.fontMono; pixelSize: Theme.px(12) } } }
                Row {
                    visible: root.searching
                    anchors { right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(8)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.hits.length + (root.hits.length === 1 ? " match" : " matches")
                        color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                    }
                    MouseArea {
                        id: clearBtn
                        width: Theme.px(20); height: Theme.px(20)
                        anchors.verticalCenter: parent.verticalCenter
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.query = ""
                        Rectangle {
                            anchors.fill: parent; radius: height / 2
                            color: Theme.wash(clearBtn.containsMouse ? 0.14 : 0.06)
                        }
                        Text {
                            anchors.centerIn: parent; text: "×"
                            color: clearBtn.containsMouse ? Theme.primary : Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold }
                        }
                    }
                }
            }
            // results
            Column {
                visible: root.searching
                width: parent.width; spacing: Theme.px(2)
                Repeater {
                    model: root.hits
                    delegate: MouseArea {
                        id: hit
                        required property var modelData
                        required property int index
                        width: parent.width; height: Theme.px(52)
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: root.sel = index
                        onClicked: root.jump(modelData)
                        Rectangle { anchors.fill: parent; radius: Theme.px(10); color: root.sel === hit.index ? Theme.wash(0.08) : "transparent" }
                        Column { anchors { left: parent.left; leftMargin: Theme.px(10); right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter } spacing: Theme.px(1)
                            Row { spacing: Theme.px(8)
                                Text { text: hit.modelData.label.trim(); color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium } }
                                Text { text: root.tabs[hit.modelData.tab].name + (hit.modelData.sec ? "  ›  " + hit.modelData.sec : ""); color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                                    anchors.verticalCenter: parent.verticalCenter } }
                            Text { width: parent.width; text: hit.modelData.hint; elide: Text.ElideRight; color: Theme.pillDim; visible: text !== ""; font { family: Theme.fontMono; pixelSize: Theme.px(10) } } }
                    }
                }
                Text { visible: root.hits.length === 0; text: "nothing matches"; color: Theme.pillDim; topPadding: Theme.px(10); font { family: Theme.fontMono; pixelSize: Theme.px(12); italic: true } }
            }

            Row {
                visible: !root.searching
                spacing: Theme.px(10)
                topPadding: Theme.px(6); bottomPadding: Theme.px(4)
                Text { text: root.tabs[Desk.settingsTab].name; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(18); weight: Font.Bold } }
                Text { anchors.baseline: parent.children[0].baseline; text: root.countOf(Desk.settingsTab) + " settings"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            }

            GeneralTab    { id: genT; visible: Desk.settingsTab === 0 && !root.searching; onEscaped: root.done() }
            LookTab       { id: lookT; visible: Desk.settingsTab === 1 && !root.searching; onEscaped: root.done() }
            PillTab       { id: pillT; visible: Desk.settingsTab === 2 && !root.searching; onEscaped: root.done() }
            ModulesTab    { id: modsT; visible: Desk.settingsTab === 3 && !root.searching; onEscaped: root.done() }
            ControlCenterTab { id: ccT; visible: Desk.settingsTab === 4 && !root.searching; onEscaped: root.done() }
            SpotlightTab  { id: spotT; visible: Desk.settingsTab === 5 && !root.searching; onEscaped: root.done() }
            WallpaperTab  { id: wallT; visible: Desk.settingsTab === 6 && !root.searching; onOpenPicker: { root.done(); Desk.pickerOpen = true } }
            AgentTab      { id: agentT; visible: Desk.settingsTab === 7 && !root.searching; onEscaped: root.done() }
            CalendarWeatherTab { id: calwT; visible: Desk.settingsTab === 8 && !root.searching; onEscaped: root.done() }
            ActivitiesTab { id: actT; visible: Desk.settingsTab === 9 && !root.searching; onEscaped: root.done() }
            MimeAppsTab   { id: mimeT; visible: Desk.settingsTab === 10 && !root.searching; onEscaped: root.done() }
            TemplatesTab  { id: tplT; visible: Desk.settingsTab === 11 && !root.searching }
            AboutTab      { id: aboutT; visible: Desk.settingsTab === 12 && !root.searching; active: root.active && Desk.settingsTab === 12 }
        }
    }
}
