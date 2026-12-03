import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.components

// Right-click menu for a Taskbar window chip: move to monitor, move to workspace, float, pin, close.
PopupWindow {
    id: pop
    required property Item fallbackAnchor
    property Item anchorItem: null
    property var toplevel: null

    visible: false
    anchor.item: anchorItem ?? fallbackAnchor
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.margins.top: -Theme.px(10)
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: Theme.px(290)
    implicitHeight: col.implicitHeight + Theme.px(24)
    color: "transparent"

    readonly property string addr: toplevel?.lastIpcObject?.address ?? ""
    readonly property string curMon: toplevel?.workspace?.monitor?.name ?? ""
    readonly property int curWs: toplevel?.workspace?.id ?? -1
    readonly property var monitors: Hyprland.monitors.values.slice().sort((a, b) => a.x - b.x)
    readonly property var workspaces: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === curMon).sort((a, b) => a.id - b.id)

    function toggle(top, anchor) {
        if (visible && toplevel === top) { close(); return }
        toplevel = top
        anchorItem = anchor
        visible = true
    }
    function close() {
        visible = false
        toplevel = null
    }
    function run(cmd) {
        Hyprland.dispatch(cmd)
        Hyprland.refreshToplevels()
        close()
    }

    component PillBtn: MouseArea {
        id: pb
        property string label: ""
        property string glyph: ""
        property bool active: false
        property bool danger: false
        implicitWidth: pr.implicitWidth + Theme.px(14)
        implicitHeight: Theme.px(24)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: pb.active ? Theme.primary
                 : pb.danger ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, pb.containsMouse ? 0.28 : 0.14)
                 : Qt.rgba(1, 1, 1, pb.containsMouse ? 0.14 : 0.07)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Row {
            id: pr
            anchors.centerIn: parent
            spacing: Theme.px(5)
            Glyph { visible: pb.glyph !== ""; text: pb.glyph; size: Theme.px(10)
                color: pb.active ? Theme.inkOnPrimary : pb.danger ? Theme.error : Theme.pillText; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: pb.label !== ""; text: pb.label
                color: pb.active ? Theme.inkOnPrimary : pb.danger ? Theme.error : Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.skin === "block" ? Theme.px(10) : Theme.px(16)
        color: Theme.pitchOpen
        border.width: Theme.pillEdgeW; border.color: Theme.pillEdge

        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(12) }
            spacing: Theme.px(10)

            // ---- header ----
            Row {
                width: parent.width
                spacing: Theme.px(6)
                Text {
                    width: parent.width - closeBtn.width - Theme.px(6)
                    elide: Text.ElideRight
                    text: pop.toplevel?.title || pop.toplevel?.wayland?.appId || "Window"
                    color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold }
                    anchors.verticalCenter: parent.verticalCenter
                }
                MouseArea {
                    id: closeBtn
                    width: Theme.px(20); height: width
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pop.close()
                    Glyph { anchors.centerIn: parent; text: "\uf00d"; size: Theme.px(10); color: Theme.pillDim }
                }
            }

            // ---- move to monitor ----
            Column {
                width: parent.width
                spacing: Theme.px(5)
                Text { text: "MOVE TO SCREEN"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.2) } }
                Flow {
                    width: parent.width
                    spacing: Theme.px(6)
                    Repeater {
                        model: pop.monitors
                        delegate: PillBtn {
                            required property var modelData
                            label: Desk.displayName(modelData.name)
                            active: modelData.name === pop.curMon
                            onClicked: {
                                const wsId = modelData.activeWorkspace?.id ?? -1
                                if (wsId > 0 && pop.addr) pop.run("hl.dsp.window.move({ workspace = " + wsId + ", silent = true, window = 'address:" + pop.addr + "' })")
                            }
                        }
                    }
                }
            }

            // ---- move to workspace ----
            Column {
                width: parent.width
                spacing: Theme.px(5)
                visible: pop.workspaces.length > 0
                Text { text: "MOVE TO WORKSPACE"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.2) } }
                Flow {
                    width: parent.width
                    spacing: Theme.px(6)
                    Repeater {
                        model: pop.workspaces
                        delegate: PillBtn {
                            required property var modelData
                            label: String(modelData.id % 10 === 0 ? 10 : modelData.id % 10)
                            active: modelData.id === pop.curWs
                            onClicked: if (pop.addr) pop.run("hl.dsp.window.move({ workspace = " + modelData.id + ", silent = true, window = 'address:" + pop.addr + "' })")
                        }
                    }
                }
            }

            // ---- window actions ----
            Row {
                spacing: Theme.px(6)
                PillBtn { glyph: "\uf2d2"; label: "Float"; onClicked: if (pop.addr) pop.run("hl.dsp.window.float({ action = 'toggle', window = 'address:" + pop.addr + "' })") }
                PillBtn { glyph: "\uf08d"; label: "Pin"; onClicked: if (pop.addr) pop.run("hl.dsp.window.pin({ window = 'address:" + pop.addr + "' })") }
                PillBtn { glyph: "\uf00d"; label: "Close"; danger: true; onClicked: if (pop.addr) pop.run("hl.dsp.window.close({ window = 'address:" + pop.addr + "' })") }
            }
        }
    }
}
