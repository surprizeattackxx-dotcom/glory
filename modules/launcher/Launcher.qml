import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Launcher: apps in an icon grid over the blurred wallpaper · calculator (type 2*(3+4)) · commands (type > cmd).
// Opens on whichever monitor has focus. Look after shiori-shell's launcher.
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
        for (const [, a] of scored.slice(0, ql ? 21 : 35)) out.push({ kind: "app", name: a.name, sub: a.genericName || a.comment || "", icon: a.icon, entry: a })
        return out
    }
    function subseq(q, s) { let i = 0; for (const c of s) if (c === q[i]) i++; return i === q.length }

    property int sel: 0
    onResultsChanged: sel = 0
    // apps are laid out in a grid; calc/cmd results come first as one wide row
    readonly property int cols: 7
    readonly property int headCount: results.filter(r => r.kind !== "app").length
    function move(dx, dy) {
        const n = results.length
        if (!n) return
        if (sel < headCount) { if (dy > 0 || dx > 0) sel = Math.min(n - 1, sel + 1); else sel = Math.max(0, sel - 1); return }
        const i = sel - headCount
        let j = i + dx + dy * cols
        if (j < 0) { sel = headCount > 0 ? headCount - 1 : 0; return }
        sel = headCount + Math.min(n - headCount - 1, j)
    }

    function activate(r) {
        if (!r) return
        if (r.kind === "app") r.entry.execute()
        else if (r.kind === "calc") Quickshell.execDetached(["wl-copy", r.value])
        else if (r.kind === "cmd") Quickshell.execDetached(["kitty", "sh", "-c", r.cmd + "; echo; read -p 'press enter' x"])
        close()
    }

    // backdrop: the wallpaper, blurred and dimmed (shiori-style), so the
    // launcher feels like the desktop stepped back rather than a box on top
    Item {
        id: backdrop
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Rectangle { anchors.fill: parent; color: Theme.base }
        Image {
            id: wallSrc
            anchors.fill: parent
            visible: false
            source: Wall.current.kind === "image" ? "file://" + Wall.current.path : ""
            sourceSize: Qt.size(240, 135)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        MultiEffect {
            anchors.fill: parent
            source: wallSrc
            visible: wallSrc.status === Image.Ready
            blurEnabled: true; blur: 1.0; blurMax: 64; blurMultiplier: 4
            brightness: -0.18; saturation: -0.15
        }
        Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.45) }
        MouseArea { anchors.fill: parent; onClicked: win.close() }
    }

    Column {
        id: stage
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.14
        spacing: Theme.px(34)
        opacity: 0
        scale: 0.97
        Component.onCompleted: { opacity = 1; scale = 1 }
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale { SpringAnimation { spring: Motion.panelSpring.spring; damping: Motion.panelSpring.damping; epsilon: 0.001 } }

        // search pill
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.px(440); height: Theme.px(44); radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1; border.color: Theme.hairline
            Row {
                anchors { fill: parent; leftMargin: Theme.px(18); rightMargin: Theme.px(18) }
                spacing: Theme.px(12)
                Glyph { anchors.verticalCenter: parent.verticalCenter; text: "\uf002"; size: Theme.px(14); color: Theme.textDim }
                TextInput {
                    id: input
                    width: parent.width - Theme.px(30)
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    selectionColor: Theme.primary
                    font { family: Theme.fontMono; pixelSize: Theme.px(15) }
                    focus: true
                    clip: true
                    onTextChanged: win.query = text
                    Text { visible: !input.text; text: "search  ·  = calc  ·  > run"; color: Theme.textFaint; font: input.font }
                    Keys.onPressed: e => {
                        const ctrl = e.modifiers & Qt.ControlModifier
                        if (e.key === Qt.Key_Escape) { win.close(); e.accepted = true }
                        else if (e.key === Qt.Key_Right && (input.cursorPosition === input.length)) { win.move(1, 0); e.accepted = true }
                        else if (e.key === Qt.Key_Left && (input.cursorPosition === 0 || !input.text)) { win.move(-1, 0); e.accepted = true }
                        else if (e.key === Qt.Key_Down || (e.key === Qt.Key_N && ctrl)) { win.move(0, 1); e.accepted = true }
                        else if (e.key === Qt.Key_Up || (e.key === Qt.Key_P && ctrl)) { win.move(0, -1); e.accepted = true }
                        else if (e.key === Qt.Key_Tab) { win.move(1, 0); e.accepted = true }
                        else if (e.key === Qt.Key_Backtab) { win.move(-1, 0); e.accepted = true }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { win.activate(win.results[win.sel]); e.accepted = true }
                    }
                }
            }
        }

        // calc / command results: one wide row each
        Repeater {
            model: win.results.filter(r => r.kind !== "app")
            delegate: Rectangle {
                id: head
                required property var modelData
                required property int index
                readonly property bool on: index === win.sel
                anchors.horizontalCenter: parent.horizontalCenter
                width: Theme.px(440); height: Theme.px(56); radius: Theme.rControl
                color: on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18) : Qt.rgba(1, 1, 1, 0.05)
                border.width: 1; border.color: on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.4) : Theme.hairline
                Row {
                    anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: Theme.px(18) }
                    spacing: Theme.px(14)
                    Glyph { anchors.verticalCenter: parent.verticalCenter; text: head.modelData.glyph ?? ""; color: Theme.primary; size: Theme.px(18) }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: head.modelData.name; color: Theme.text; font { family: Theme.fontMono; pixelSize: Theme.px(head.modelData.kind === "calc" ? 20 : 15) } }
                        Text { text: head.modelData.sub; color: Theme.textDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                    }
                }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: win.sel = head.index; onClicked: win.activate(head.modelData) }
            }
        }

        // apps: rounded-square tiles with the name underneath
        Grid {
            id: grid
            anchors.horizontalCenter: parent.horizontalCenter
            columns: win.cols
            columnSpacing: Theme.px(18)
            rowSpacing: Theme.px(14)
            Repeater {
                model: win.results.filter(r => r.kind === "app")
                delegate: Item {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool on: index + win.headCount === win.sel
                    width: Theme.px(108); height: Theme.px(112)
                    Rectangle {
                        id: plate
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Theme.px(4)
                        width: Theme.px(68); height: width; radius: Theme.px(18)
                        color: tile.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Qt.rgba(1, 1, 1, tm.containsMouse ? 0.12 : 0.07)
                        border.width: 1
                        border.color: tile.on ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.55) : Theme.hairline
                        scale: tile.on ? 1.06 : 1
                        Behavior on scale { SpringAnimation { spring: Motion.switchSpring.spring; damping: Motion.switchSpring.damping; epsilon: 0.002 } }
                        Behavior on color { ColorAnimation { duration: Motion.hover } }
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: Theme.px(40)
                            source: Quickshell.iconPath(tile.modelData.icon ?? "", "application-x-executable")
                        }
                    }
                    Text {
                        anchors { top: plate.bottom; topMargin: Theme.px(8); horizontalCenter: parent.horizontalCenter }
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                        text: tile.modelData.name
                        color: tile.on ? Theme.text : Theme.textDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(11) }
                    }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: win.sel = tile.index + win.headCount; onClicked: win.activate(tile.modelData) }
                }
            }
        }
    }
}
