import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Launcher: apps · calculator (type 2*(3+4)) · commands (type > cmd). Opens on whichever monitor has focus.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function close() { Desk.launcherOpen = false }

    // ---- results ----
    property string query: ""
    readonly property var results: {
        const q = query.trim()
        const out = []
        if (q.startsWith(">")) {
            out.push({ kind: "cmd", name: "Run  " + q.slice(1).trim(), sub: "in a terminal", cmd: q.slice(1).trim(), glyph: "\uf120" })
            return out
        }
        if (Calc.looksLikeMath(q)) {
            const v = Calc.evaluate(q)
            if (v !== null) out.push({ kind: "calc", name: String(v), sub: q + "  ·  Enter copies", value: String(v), glyph: "\uf1ec" })
        }
        const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay)
        const ql = q.toLowerCase()
        const scored = []
        for (const a of apps) {
            let s = 0
            const n = a.name.toLowerCase()
            if (!ql) s = 1
            else if (n.startsWith(ql)) s = 100 - n.length * 0.1
            else if (n.includes(ql)) s = 60
            else if ((a.genericName ?? "").toLowerCase().includes(ql)) s = 40
            else if ((a.keywords ?? []).join(" ").toLowerCase().includes(ql)) s = 30
            else if (subseq(ql, n)) s = 15
            if (s > 0) scored.push([s, a])
        }
        scored.sort((x, y) => y[0] - x[0] || x[1].name.localeCompare(y[1].name))
        for (const [, a] of scored.slice(0, 9)) out.push({ kind: "app", name: a.name, sub: a.genericName || a.comment || "", icon: a.icon, entry: a })
        return out
    }
    function subseq(q, s) { let i = 0; for (const c of s) if (c === q[i]) i++; return i === q.length }

    property int sel: 0
    onResultsChanged: sel = 0

    function activate(r) {
        if (!r) return
        if (r.kind === "app") r.entry.execute()
        else if (r.kind === "calc") Quickshell.execDetached(["wl-copy", r.value])
        else if (r.kind === "cmd") Quickshell.execDetached(["kitty", "sh", "-c", r.cmd + "; echo; read -p 'press enter' x"])
        close()
    }

    // scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.02, 0.03, 0.06, 0.55)
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 180 } }
        MouseArea { anchors.fill: parent; onClicked: win.close() }
    }

    Glass {
        id: card
        width: Theme.px(560)
        height: field.height + list.height + Theme.px(44) + (list.count ? Theme.px(14) : 0)
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.26
        radius: Theme.rCard
        fill: Qt.rgba(Theme.raised.r, Theme.raised.g, Theme.raised.b, 0.82)
        // springy arrival
        scale: 0.94
        opacity: 0
        Component.onCompleted: { scale = 1; opacity = 1 }
        Behavior on scale { SpringAnimation { spring: Motion.panelSpring.spring; damping: Motion.panelSpring.damping; epsilon: 0.001 } }
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Behavior on height { SpringAnimation { spring: Motion.panelSpring.spring; damping: Motion.panelSpring.damping; epsilon: 0.5 } }

        Column {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(22) }
            spacing: Theme.px(14)

            Row {
                id: field
                width: parent.width; height: Theme.px(44)
                spacing: Theme.px(14)
                Glyph { anchors.verticalCenter: parent.verticalCenter; text: "\uf002"; size: Theme.px(18); color: Theme.primary }
                TextInput {
                    id: input
                    width: parent.width - Theme.px(40)
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    selectionColor: Theme.primary
                    font { family: Theme.fontDisplay; pixelSize: Theme.px(22) }
                    focus: true
                    clip: true
                    onTextChanged: win.query = text
                    Text { visible: !input.text; text: "Search apps, calculate, or > run"; color: Theme.textFaint; font: input.font }
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) { win.close(); e.accepted = true }
                        else if (e.key === Qt.Key_Down || (e.key === Qt.Key_N && e.modifiers & Qt.ControlModifier) || e.key === Qt.Key_Tab) { win.sel = Math.min(win.results.length - 1, win.sel + 1); e.accepted = true }
                        else if (e.key === Qt.Key_Up || (e.key === Qt.Key_P && e.modifiers & Qt.ControlModifier) || e.key === Qt.Key_Backtab) { win.sel = Math.max(0, win.sel - 1); e.accepted = true }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { win.activate(win.results[win.sel]); e.accepted = true }
                    }
                }
            }

            ListView {
                id: list
                width: parent.width
                height: Math.min(count, 9) * Theme.px(54)
                interactive: false
                model: win.results
                clip: true
                currentIndex: win.sel
                delegate: Item {
                    id: del
                    required property var modelData
                    required property int index
                    width: list.width; height: Theme.px(54)
                    readonly property bool on: index === win.sel
                    Rectangle {
                        anchors.fill: parent; anchors.margins: Theme.px(2)
                        radius: Theme.rControl
                        color: del.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16) : "transparent"
                        border.width: del.on ? 1 : 0; border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35)
                        Behavior on color { ColorAnimation { duration: Motion.hover } }
                    }
                    Row {
                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: Theme.px(14) }
                        spacing: Theme.px(14)
                        Item {
                            width: Theme.px(34); height: Theme.px(34)
                            IconImage {
                                anchors.fill: parent; visible: del.modelData.kind === "app"
                                source: Quickshell.iconPath(del.modelData.icon ?? "", "application-x-executable")
                            }
                            Glyph { anchors.centerIn: parent; visible: del.modelData.kind !== "app"; text: del.modelData.glyph ?? ""; color: Theme.primary; size: Theme.px(22) }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: del.modelData.name; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.px(del.modelData.kind === "calc" ? 24 : 17); weight: Font.Medium } }
                            Text { visible: text !== ""; text: del.modelData.sub; color: Theme.textDim; font { family: Theme.fontText; pixelSize: Theme.px(12) } }
                        }
                    }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: win.sel = del.index; onClicked: win.activate(del.modelData) }
                }
            }
        }
    }
}
