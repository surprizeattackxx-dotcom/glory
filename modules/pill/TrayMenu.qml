import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.core
import qs.components

// Tray icon menu, drawn by GLORY from the app's own DBusMenu entries.
// Qt's platform menu (SystemTrayItem.display) needs QApplication mode and still cannot attach a popup to a
// layer-shell surface, so it draws nothing here; this is the menu instead.
// Click an entry with children to drill in, the top row goes back, a click anywhere else or Esc closes it.
PanelWindow {
    id: win
    required property string screenName
    property var item: null                  // the SystemTrayItem this menu belongs to
    property var anchorItem: null             // the tray icon that was clicked
    property var fallbackItem: null            // the pill holding it, for the IPC test path
    property var path: []                    // [{ title, menu }], the last one is on screen
    readonly property var top: path.length > 0 ? path[path.length - 1] : null
    readonly property var entries: opener.children ? opener.children.values : []

    screen: Quickshell.screens.find(s => s.name === screenName) ?? null
    visible: item !== null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-tray"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // the icon's place on the screen, so the menu hangs off it
    readonly property var spot: anchorItem ?? fallbackItem
    readonly property var spotWin: spot ? spot.Window.window : null
    // the icon's top-left corner in screen coordinates (mapToGlobal does not cross windows, the item's own
    // window position plus its local position does)
    readonly property point iconAt: spot && spotWin ? Qt.point(spotWin.x + spot.x, spotWin.y + spot.y)
        : Qt.point(screen ? screen.x + screen.width / 2 : 0, screen ? screen.y + screen.height / 2 : 0)
    readonly property real iconW: spot ? spot.width : 0
    readonly property real iconH: spot ? spot.height : 0
    readonly property real cardW: card.width
    readonly property real cardH: card.height
    readonly property real cardX: Math.max(Theme.px(8), Math.min(screen ? screen.width - cardW - Theme.px(8) : 0,
                                                                 iconAt.x - (screen ? screen.x : 0) + iconW - cardW))
    // above the icon by default, below it when the menu would run off the top
    readonly property real above: iconAt.y - (screen ? screen.y : 0) - cardH - Theme.px(10)
    readonly property real cardY: above >= Theme.px(8) ? above
        : Math.min((screen ? screen.height : 0) - cardH - Theme.px(8), iconAt.y - (screen ? screen.y : 0) + iconH + Theme.px(10))

    function open(it, anchor) {
        item = it
        anchorItem = anchor ?? null
        path = [{ title: it.title !== "" ? it.title : it.id, menu: it.menu }]
    }
    function close() { item = null; anchorItem = null; path = [] }
    function toggle(it, anchor) { if (item === it) close(); else open(it, anchor) }
    function fire(entry) {
        if (!entry.enabled) return
        if (entry.hasChildren) { path = path.concat([{ title: entry.text, menu: entry }]); return }
        close()
        entry.triggered()
    }
    function back() { if (path.length > 1) path = path.slice(0, path.length - 1) }
    // qs -c glory ipc call pill-<screen> tray <index>
    function openIndex(i) {
        const it = SystemTray.items.values[i]
        if (!it) return "no tray item " + i + " (count " + SystemTray.items.values.length + ")"
        if (!it.hasMenu) return it.id + " has no menu"
        open(it, null)
        return "opened " + it.id
    }
    function state(): string {
        return JSON.stringify({ visible: visible, at: [Math.round(cardX), Math.round(cardY)], size: [Math.round(cardW), Math.round(cardH)],
            entries: entries.length, page: top ? top.title : "", item: item ? item.id : "" })
    }

    QsMenuOpener { id: opener; menu: win.top ? win.top.menu : null }
    // click anywhere else to close
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
        focus: true
        Keys.onEscapePressed: win.close()
    }

    Rectangle {
        id: card
        x: win.cardX
        y: win.cardY
        width: Math.max(Theme.px(186), Math.min(Theme.px(340), col.implicitWidth + Theme.px(26)))
        height: Math.min(Theme.px(560), col.implicitHeight + Theme.px(16))
        radius: Theme.skin === "block" ? Theme.px(9) : Theme.px(14)
        color: Theme.pitch
        border.width: Theme.pillEdgeW
        border.color: Theme.pillEdge

        Column {
            id: col
            x: Theme.px(13)
            y: Theme.px(8)
            width: card.width - Theme.px(26)

            // back to the parent menu
            Item {
                width: col.width
                height: win.path.length > 1 ? Theme.px(26) : 0
                visible: height > 0
                Glyph {
                    text: "\uf104"
                    size: Theme.px(10)
                    color: Theme.pillDim
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                }
                Text {
                    anchors { left: parent.left; leftMargin: Theme.px(16); right: parent.right; verticalCenter: parent.verticalCenter }
                    text: win.top ? win.top.title : ""
                    elide: Text.ElideRight
                    color: Theme.pillDim
                    font { family: Theme.fontText; pixelSize: Theme.px(11); weight: Font.Medium }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 1; color: Theme.hairline
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.back() }
            }

            Repeater {
                model: win.entries
                delegate: Item {
                    id: row
                    required property var modelData
                    width: col.width
                    height: modelData.isSeparator ? Theme.px(9) : Theme.px(28)

                    Rectangle {
                        visible: row.modelData.isSeparator
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 1; color: Theme.hairline
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.px(7)
                        color: ma.containsMouse && !row.modelData.isSeparator ? Theme.pillHi : "transparent"
                    }

                    IconImage {
                        id: ent
                        anchors { left: parent.left; leftMargin: Theme.px(4); verticalCenter: parent.verticalCenter }
                        width: Theme.px(14); height: Theme.px(14)
                        source: row.modelData.icon
                        visible: source != "" && !row.modelData.isSeparator
                    }
                    Text {
                        anchors {
                            left: ent.visible ? ent.right : parent.left
                            leftMargin: ent.visible ? Theme.px(8) : Theme.px(6)
                            right: tail.left; rightMargin: Theme.px(8)
                            verticalCenter: parent.verticalCenter
                        }
                        text: row.modelData.text
                        visible: !row.modelData.isSeparator
                        elide: Text.ElideRight
                        color: row.modelData.enabled ? Theme.pillText : Theme.pillDim
                        font { family: Theme.fontText; pixelSize: Theme.px(12) }
                    }
                    Row {
                        id: tail
                        anchors { right: parent.right; rightMargin: Theme.px(6); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(5)
                        Glyph {
                            visible: row.modelData.checkState === Qt.Checked
                            text: "\uf00c"
                            size: Theme.px(10)
                            color: Theme.primary
                        }
                        Glyph {
                            visible: row.modelData.hasChildren && !row.modelData.isSeparator
                            text: "\uf105"
                            size: Theme.px(10)
                            color: Theme.pillDim
                        }
                    }
                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !row.modelData.isSeparator && row.modelData.enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: win.fire(row.modelData)
                    }
                }
            }

            // a menu that arrived empty (or is still loading)
            Text {
                visible: win.entries.length === 0
                width: col.width
                height: visible ? Theme.px(26) : 0
                text: "no actions"
                color: Theme.pillDim
                font { family: Theme.fontText; pixelSize: Theme.px(11) }
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
