import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// macOS Tahoe dock (Settings → Pill & Islands → Bottom style = Dock). Measured on Tahoe 26 in a VM:
// glass 1.2 tiles tall, icon art 0.8 tile, corner radius 0.43 of the height, 5 pt off the bottom edge,
// running dot 4 pt under the art, name label in a dark glass pill 9 pt above the dock.
//   pinned apps | separator | running apps that aren't pinned | separator | Control Center, Trash
// Click: open, or bring its window up (again = next window). Right click: Keep in Dock / Quit.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    anchors { bottom: true; left: true; right: true }
    readonly property int above: Theme.t(150)              // room for the name label and the menu
    // the Downloads fan/grid needs most of the screen while it is out
    readonly property bool stackOut: stack.open || stack.p > 0.01
    implicitHeight: Theme.dockH + Theme.dockGap + (stackOut ? Math.round(modelData.height * 0.85) : above)
    exclusiveZone: Theme.dockH + Theme.dockGap + Theme.t(4)
    color: "transparent"
    WlrLayershell.namespace: "glory-dock"
    WlrLayershell.layer: WlrLayer.Top
    readonly property real winY: modelData.height - height
    mask: Region { item: menu.visible || stack.open ? catcher : glass }
    // Esc closes the stack; the keyboard is only taken while it is out and the pointer is on this monitor
    WlrLayershell.keyboardFocus: stack.open && (Hyprland.focusedMonitor?.name ?? modelData.name) === modelData.name ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ---- what's in it ----------------------------------------------------------------------
    function entryOf(id) { return DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) }
    function idOfTop(t) {
        const a = t.wayland?.appId ?? t.lastIpcObject?.class ?? ""
        return entryOf(a)?.id ?? a
    }
    readonly property var defaults: {
        const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay)
        const top = apps.filter(a => Frecency.score(a.id) > 0).sort((a, b) => Frecency.score(b.id) - Frecency.score(a.id)).slice(0, 10).map(a => a.id)
        return top.length ? top : ["org.kde.dolphin", "com.brave.Browser", "kitty", "steam", "com.discordapp.Discord", "org.kde.kate"].filter(id => entryOf(id))
    }
    readonly property var pinned: Array.from(Config.s.dockApps ?? []).length ? Array.from(Config.s.dockApps) : defaults
    readonly property var running: {
        const m = {}
        for (const t of Hyprland.toplevels.values) {
            const id = idOfTop(t)
            if (!id) continue
            ;(m[id] = m[id] || []).push(t)
        }
        return m
    }
    readonly property var leftItems: pinned.map(id => ({ id: id, pinned: true }))
    readonly property var midItems: Object.keys(running).filter(id => pinned.indexOf(id) < 0).map(id => ({ id: id, pinned: false }))

    function pin(id, on) {
        const l = pinned.slice()
        const i = l.indexOf(id)
        if (on && i < 0) l.push(id)
        if (!on && i >= 0) l.splice(i, 1)
        Config.s.dockApps = l
    }
    function quit(id) {
        for (const t of (running[id] ?? [])) {
            const addr = t.lastIpcObject?.address ?? t.address ?? ""
            if (addr) Hyprland.dispatch("hl.dsp.window.close({ window = 'address:" + (String(addr).startsWith("0x") ? addr : "0x" + addr) + "' })")
        }
    }
    function open(id, item) {
        const wins = running[id] ?? []
        if (wins.length) {
            const cur = wins.findIndex(t => t.activated)
            const next = wins[cur < 0 ? 0 : (cur + 1) % wins.length]
            if (next.wayland) next.wayland.activate()
            else Hyprland.dispatch("hl.dsp.focus({ window = 'address:0x" + next.address + "' })")
            return
        }
        const e = entryOf(id)
        if (!e) return
        Frecency.bump(e.id)
        Desk.launchEntry(e)
        item.bounce()
    }

    // ---- the glass -------------------------------------------------------------------------
    Item {
        id: glass
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.dockGap }
        width: row.implicitWidth + Theme.t(8)
        height: Theme.dockH
        Behavior on width { NumberAnimation { duration: Motion.ms(220); easing.type: Easing.OutCubic } }
        readonly property real radius: Math.round(height * 0.43)

        TahoeGlass { radius: glass.radius; hostScreen: win.modelData; hostWinY: win.winY; tick: glass.width
            tint: Qt.rgba(0.92, 0.94, 0.96, 1); tintAlpha: 0.10; wash: 0.10; rim: 0.42 }

        Row {
            id: row
            anchors.centerIn: parent
            Repeater { model: win.leftItems; delegate: appItem }
            Sep { visible: win.midItems.length > 0 }
            Repeater { model: win.midItems; delegate: appItem }
            Sep { visible: Config.s.dockCc || Config.s.dockTrash || Config.s.dockDownloads }
            Slot {
                id: dlSlot
                visible: Config.s.dockDownloads
                label: "Downloads"
                onActivated: { menu.visible = false; stack.open = !stack.open }
                IconImage { anchors.centerIn: parent; implicitSize: Math.round(Theme.dockTile * 0.8)
                    source: Quickshell.iconPath("folder-download", "folder") }
            }
            Slot {
                visible: Config.s.dockCc
                label: "Control Center"
                onActivated: { Desk.pillScreen = win.modelData.name; Desk.pillState = Desk.pillState === "control" ? "" : "control" }
                Rectangle {     // drawn icon: a dark squircle with the toggles glyph
                    anchors.centerIn: parent
                    width: Math.round(Theme.dockTile * 0.8); height: width; radius: width * 0.225
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#5b5d66" }
                        GradientStop { position: 1; color: "#26272c" }
                    }
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
                    Glyph { anchors.centerIn: parent; text: "\uf1de"; size: parent.width * 0.46; color: "white" }
                }
            }
            Slot {
                visible: Config.s.dockTrash
                label: "Trash"
                onActivated: Quickshell.execDetached(["gio", "open", "trash:///"])
                IconImage { anchors.centerIn: parent; implicitSize: Math.round(Theme.dockTile * 0.8)
                    source: Quickshell.iconPath(trash.full ? "user-trash-full" : "user-trash", "user-trash") }
            }
        }
    }

    // ---- pieces ----------------------------------------------------------------------------
    component Sep: Item {
        width: Theme.t(13); height: Theme.dockH
        Rectangle { anchors.centerIn: parent; width: Math.max(1, Theme.t(1)); height: Math.round(Theme.dockTile * 0.72); color: Qt.rgba(1, 1, 1, 0.28) }
    }

    // one icon slot: hover label, press dim, bounce
    component Slot: MouseArea {
        id: s
        property string label: ""
        property bool lit: false               // running dot
        signal activated()
        signal menuWanted()
        width: Theme.dockTile; height: Theme.dockH
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton) s.menuWanted(); else s.activated() }
        onContainsMouseChanged: if (containsMouse) { tip.target = s; tip.text = s.label } else if (tip.target === s) tip.target = null
        property real hop: 0
        function bounce() { hopAnim.restart() }
        function settle() { hopAnim.stop(); hop = 0 }
        SequentialAnimation {
            id: hopAnim
            loops: 3
            NumberAnimation { target: s; property: "hop"; to: Theme.dockTile * 0.42; duration: 260; easing.type: Easing.OutQuad }
            NumberAnimation { target: s; property: "hop"; to: 0; duration: 260; easing.type: Easing.InQuad }
        }
        transform: Translate { y: -s.hop }
        opacity: pressed ? 0.62 : 1
        Rectangle {
            visible: s.lit
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.t(3) }
            width: Theme.t(4); height: width; radius: width / 2
            color: Qt.rgba(1, 1, 1, 0.82)
        }
    }

    Component {
        id: appItem
        Slot {
            id: ai
            required property var modelData
            readonly property var entry: win.entryOf(modelData.id)
            readonly property var wins: win.running[modelData.id] ?? []
            label: entry?.name ?? modelData.id
            lit: wins.length > 0
            onWinsChanged: if (wins.length > 0) ai.settle()
            onActivated: win.open(modelData.id, ai)
            onMenuWanted: menu.show(ai, modelData.id)
            IconImage {
                anchors.centerIn: parent
                implicitSize: Math.round(Theme.dockTile * 0.8)
                readonly property string ic: ai.entry?.icon ?? ai.modelData.id.toLowerCase()
                source: ic.startsWith("/") ? "file://" + ic : (Quickshell.iconPath(ic, true) || Quickshell.iconPath(ai.modelData.id.toLowerCase(), true) || Quickshell.iconPath(ic.split(".").pop().toLowerCase(), "application-x-executable"))
            }
        }
    }

    // ---- name label above the hovered icon ---------------------------------------------------
    Rectangle {
        id: tip
        property var target: null
        property string text: ""
        visible: target !== null && !menu.visible && !stack.open
        readonly property point c: target ? target.mapToItem(win.contentItem, target.width / 2, 0) : Qt.point(0, 0)
        x: Math.round(c.x - width / 2)
        y: glass.y - height - Theme.t(9)
        width: tipText.implicitWidth + Theme.t(22); height: Theme.t(26); radius: Theme.t(9)
        color: Qt.rgba(0.16, 0.17, 0.18, 0.86)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
        Text { id: tipText; anchors.centerIn: parent; text: tip.text; color: Qt.rgba(1, 1, 1, 0.92)
            font { family: Theme.fontTahoe; pixelSize: Theme.t(13) } }
        Rectangle {        // the little notch
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.bottom }
            width: Theme.t(9); height: width; rotation: 45; z: -1
            color: tip.color
        }
    }

    // ---- right-click menu ---------------------------------------------------------------------
    Rectangle {
        id: menu
        property var anchorItem: null
        property string appId: ""
        visible: false
        function show(item, id) { anchorItem = item; appId = id; visible = true }
        readonly property point c: anchorItem ? anchorItem.mapToItem(win.contentItem, anchorItem.width / 2, 0) : Qt.point(0, 0)
        x: Math.round(Math.max(Theme.t(6), Math.min(win.width - width - Theme.t(6), c.x - width / 2)))
        y: glass.y - height - Theme.t(8)
        width: Theme.t(190); height: mcol.implicitHeight + Theme.t(10); radius: Theme.t(12)
        color: Qt.rgba(0.14, 0.15, 0.16, 0.92)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16)
        readonly property bool isPinned: win.pinned.indexOf(appId) >= 0
        readonly property bool isRunning: (win.running[appId] ?? []).length > 0
        Column {
            id: mcol
            x: Theme.t(5); y: Theme.t(5); width: parent.width - Theme.t(10)
            Repeater {
                model: [
                    { t: menu.isRunning ? "New Window" : "Open", a: "open" },
                    { t: menu.isPinned ? "Remove from Dock" : "Keep in Dock", a: "pin" },
                    { t: "Quit", a: "quit", hide: !menu.isRunning }
                ].filter(r => !r.hide)
                delegate: MouseArea {
                    required property var modelData
                    width: mcol.width; height: Theme.t(24); hoverEnabled: true
                    onClicked: {
                        const id = menu.appId
                        menu.visible = false
                        if (modelData.a === "open") { const e = win.entryOf(id); if (e) { Frecency.bump(e.id); Desk.launchEntry(e) } }
                        else if (modelData.a === "pin") win.pin(id, !menu.isPinned)
                        else win.quit(id)
                    }
                    Rectangle { anchors.fill: parent; radius: Theme.t(6); color: parent.containsMouse ? "#0a84ff" : "transparent" }
                    Text { x: Theme.t(10); anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: "white"
                        font { family: Theme.fontTahoe; pixelSize: Theme.t(13) } }
                }
            }
        }
    }
    // while the menu is up the whole strip takes clicks: anywhere off the menu closes it
    MouseArea { id: catcher; anchors.fill: parent; z: -1; enabled: menu.visible || stack.open; acceptedButtons: Qt.AllButtons
        onClicked: { menu.visible = false; stack.open = false } }

    // ---- Downloads stack (fan / grid) ----------------------------------------------------------
    DockStack {
        id: stack
        z: 5
        anchorX: { void glass.width; void glass.x; return dlSlot.mapToItem(win.contentItem, dlSlot.width / 2, 0).x }
        baseY: glass.y
        hostScreen: win.modelData; hostWinY: win.winY
        onClosed: open = false
        focus: open
        Keys.onEscapePressed: open = false
    }

    // ---- trash state ---------------------------------------------------------------------------
    QtObject { id: trash; property bool full: false }
    Process {
        id: trashPoll
        command: ["sh", "-c", "ls -A \"$HOME/.local/share/Trash/files\" 2>/dev/null | head -c 1"]
        stdout: StdioCollector { onStreamFinished: trash.full = text.length > 0 }
    }
    Timer { interval: 8000; running: Config.s.dockTrash; repeat: true; triggeredOnStart: true; onTriggered: trashPoll.running = true }

    IpcHandler {
        target: "dock-" + win.modelData.name
        function state(): string { return JSON.stringify({ pinned: win.pinned, running: Object.keys(win.running), w: Math.round(glass.width), h: Math.round(glass.height) }) }
        function hover(i: string): string { const it = row.children.filter(c => c.label !== undefined && c.visible)[parseInt(i)]; if (!it) return "no"; tip.target = it; tip.text = it.label; return it.label }
        function unhover(): void { tip.target = null }
        function menuAt(i: string): string { const it = row.children.filter(c => c.label !== undefined && c.visible && c.modelData)[parseInt(i)]; if (!it) return "no"; menu.show(it, it.modelData.id); return it.modelData.id }
        function closeMenu(): void { menu.visible = false }
        function stackOpen(on: bool): string { stack.open = on; return stack.stateText() }
        function stackState(): string { return stack.stateText() }
    }
}
