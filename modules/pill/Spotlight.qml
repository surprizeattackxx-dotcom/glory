import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Spotlight state of the pill: title + count, search field, app list.
// Prefixes: = math · ? web · > run in a terminal. (ChillPill-style layout.)
Item {
    id: root
    property bool active: false
    signal done()
    implicitHeight: col.implicitHeight + Theme.px(32)

    onActiveChanged: if (active) { input.text = ""; input.forceActiveFocus() } else input.focus = false

    property string query: ""
    readonly property var results: {
        const q = query.trim()
        const out = []
        if (q.startsWith(">")) {
            const c = q.slice(1).trim()
            out.push({ kind: "cmd", name: c ? "Run  " + c : "Type a command", sub: "in a terminal", cmd: c, glyph: "\uf120" })
            return out
        }
        if (q.startsWith("?")) {
            const w = q.slice(1).trim()
            out.push({ kind: "web", name: w ? "Search  " + w : "Type to search the web", sub: "duckduckgo.com", url: "https://duckduckgo.com/?q=" + encodeURIComponent(w), glyph: "\uf0ac" })
            return out
        }
        const m = q.startsWith("=") ? q.slice(1).trim() : q
        if (q.startsWith("=") || Calc.looksLikeMath(m)) {
            const v = Calc.evaluate(m)
            if (v !== null) out.push({ kind: "calc", name: String(v), sub: m + "  ·  enter copies", value: String(v), glyph: "\uf1ec" })
            if (q.startsWith("=")) return out
        }
        const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay)
        const ql = q.toLowerCase()
        const scored = []
        for (const a of apps) {
            const n = a.name.toLowerCase()
            let s = 0
            if (!ql) s = 1
            else if (n.startsWith(ql)) s = 100 - n.length * 0.1
            else if (n.includes(ql)) s = 60
            else if ((a.genericName ?? "").toLowerCase().includes(ql)) s = 40
            else if ((a.keywords ?? []).join(" ").toLowerCase().includes(ql)) s = 30
            else if (subseq(ql, n)) s = 15
            if (s > 0) scored.push([s, a])
        }
        scored.sort((x, y) => y[0] - x[0] || x[1].name.localeCompare(y[1].name))
        for (const [, a] of scored) out.push({ kind: "app", name: a.name, sub: a.comment || a.genericName || "", icon: a.icon, entry: a })
        return out
    }
    function subseq(q, s) { let i = 0; for (const c of s) if (c === q[i]) i++; return i === q.length }
    property int sel: 0
    onResultsChanged: sel = 0

    function activate(r) {
        if (!r) return
        if (r.kind === "app") r.entry.execute()
        else if (r.kind === "calc") Quickshell.execDetached(["wl-copy", r.value])
        else if (r.kind === "web" && r.url) Quickshell.execDetached(["xdg-open", r.url])
        else if (r.kind === "cmd" && r.cmd) Quickshell.execDetached(["kitty", "sh", "-c", r.cmd + "; echo; read -p 'press enter' x"])
        done()
    }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(12)

        Item {
            width: parent.width; height: Theme.px(20)
            Text { text: "Spotlight"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } anchors.verticalCenter: parent.verticalCenter }
            Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: root.results.length ? (root.sel + 1) + " / " + root.results.length : "0"
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
        }

        Rectangle {
            width: parent.width; height: Theme.px(36); radius: Theme.px(10)
            color: Theme.pitchCard
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: Theme.px(12); rightMargin: Theme.px(12) }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.pillText
                selectionColor: Theme.primary
                font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                clip: true
                onTextChanged: root.query = text
                Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter
                    text: "search apps, =math, ?web, >cmd"; color: Theme.pillDim; font: input.font }
                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier
                    if (e.key === Qt.Key_Escape) { root.done(); e.accepted = true }
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab || (e.key === Qt.Key_N && ctrl)) { root.sel = Math.min(root.results.length - 1, root.sel + 1); e.accepted = true }
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (e.key === Qt.Key_P && ctrl)) { root.sel = Math.max(0, root.sel - 1); e.accepted = true }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.activate(root.results[root.sel]); e.accepted = true }
                }
            }
        }

        ListView {
            id: list
            width: parent.width
            height: Math.min(count, 7) * Theme.px(48)
            model: root.results
            currentIndex: root.sel
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 90
            highlight: Rectangle { radius: Theme.px(10); color: Theme.pitchCard }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: list.width; height: Theme.px(48)
                Row {
                    anchors { left: parent.left; leftMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(12)
                    Rectangle {
                        width: Theme.px(28); height: width; radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.07)
                        anchors.verticalCenter: parent.verticalCenter
                        IconImage { anchors.centerIn: parent; implicitSize: Theme.px(22); visible: row.modelData.kind === "app"
                            source: Quickshell.iconPath(row.modelData.icon ?? "", "application-x-executable") }
                        Glyph { anchors.centerIn: parent; visible: row.modelData.kind !== "app"; text: row.modelData.glyph ?? ""; size: Theme.px(13); color: Theme.primary }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: list.width - Theme.px(70)
                        Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.name; color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Medium } }
                        Text { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: row.modelData.sub; color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    }
                }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: root.sel = row.index; onClicked: root.activate(row.modelData) }
            }
        }
    }
}
