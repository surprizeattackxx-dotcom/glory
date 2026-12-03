import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Left pill island: privacy dot, workspaces (circles or Pac-Man), and active-workspace taskbar.
Row {
    id: root
    property string screenName: ""
    signal wsHover(var ws, Item anchor)
    signal winMenu(var toplevel, Item anchor)
    spacing: Theme.px(16)

    // ---- privacy: red dot while something uses the mic / camera / screen ----
    MouseArea {
        id: priv
        visible: Config.s.privacy && Privacy.any
        width: privRow.implicitWidth + Theme.px(14); height: Theme.px(22)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.16) }
        Row {
            id: privRow
            anchors.centerIn: parent
            spacing: Theme.px(5)
            Rectangle {
                width: Theme.px(7); height: width; radius: width / 2; color: Theme.error
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity { running: priv.visible; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700 }
                    NumberAnimation { to: 1; duration: 700 } }
            }
            Glyph { visible: Privacy.mic; text: "\uf130"; size: Theme.px(10); color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
            Glyph { visible: Privacy.video; text: "\uf03d"; size: Theme.px(10); color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
            Text {
                visible: priv.containsMouse
                anchors.verticalCenter: parent.verticalCenter
                text: Privacy.summary; color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(10) }
            }
        }
    }

    PacmanWorkspaces {
        visible: Config.s.showWorkspaces && Config.s.wsStyle === "pacman"
        anchors.verticalCenter: parent.verticalCenter
        screenName: root.screenName
    }

    Row {
        visible: Config.s.showWorkspaces && Config.s.wsStyle !== "pacman"
        spacing: Theme.px(6)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: Hyprland.workspaces
            delegate: MouseArea {
                id: ws
                required property var modelData
                readonly property bool mine: modelData.id > 0 && modelData.monitor?.name === root.screenName
                readonly property bool on: modelData.active
                readonly property var wins: modelData.toplevels.values
                readonly property int shown: Math.min(wins.length, 3)
                visible: mine
                width: mine ? Math.max(Theme.px(22), wsRow.implicitWidth + Theme.px(12)) : 0
                height: Theme.px(22)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modelData.activate()
                onContainsMouseChanged: root.wsHover(containsMouse ? modelData : null, ws)
                Behavior on width { NumberAnimation { duration: 140 } }
                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    color: ws.on ? Theme.pillText : Qt.rgba(1, 1, 1, ws.containsMouse ? 0.16 : 0.09)
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }
                Row {
                    id: wsRow
                    anchors.centerIn: parent
                    spacing: Theme.px(4)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ws.modelData.id % 10 === 0 ? 10 : ws.modelData.id % 10
                        color: ws.on ? Theme.pitch : Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold }
                    }
                    Repeater {
                        model: Config.s.showAppIcons ? ws.wins.slice(0, ws.shown) : []
                        delegate: IconImage {
                            required property var modelData
                            readonly property string appId: modelData.wayland?.appId ?? modelData.lastIpcObject?.class ?? ""
                            readonly property var entry: appId ? DesktopEntries.heuristicLookup(appId) : null
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: Theme.px(14)
                            source: Quickshell.iconPath(entry?.icon ?? appId.toLowerCase(), "application-x-executable")
                        }
                    }
                    Text {
                        visible: Config.s.showAppIcons && ws.wins.length > 3
                        anchors.verticalCenter: parent.verticalCenter
                        text: "+" + (ws.wins.length - 3)
                        color: ws.on ? Theme.pitch : Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(9) }
                    }
                }
            }
        }
    }

    // ---- taskbar: open windows on this monitor's active workspace ----
    readonly property var taskbarWins: {
        if (!Config.s.showTaskbar) return []
        const out = []
        for (const t of Hyprland.toplevels.values) {
            if (t.workspace?.monitor?.name === root.screenName && t.workspace?.active) out.push(t)
        }
        return out
    }
    Row {
        visible: Config.s.showTaskbar && root.taskbarWins.length > 0
        spacing: Theme.px(4)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: root.taskbarWins
            delegate: MouseArea {
                id: tb
                required property var modelData
                readonly property bool focused: modelData.activated === true
                readonly property string appId: modelData.wayland?.appId ?? modelData.lastIpcObject?.class ?? ""
                readonly property var entry: appId ? DesktopEntries.heuristicLookup(appId) : null
                readonly property string label: (entry?.name ?? appId ?? modelData.title ?? "").trim()
                width: tbRow.implicitWidth + Theme.px(10)
                height: Theme.px(22)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onClicked: m => {
                    if (m.button === Qt.MiddleButton) {
                        const addr = tb.modelData.lastIpcObject?.address ?? ""
                        if (addr) Hyprland.dispatch("hl.dsp.window.close({ window = 'address:" + addr + "' })")
                        return
                    }
                    if (m.button === Qt.RightButton) {
                        root.winMenu(tb.modelData, tb)
                        return
                    }
                    if (tb.modelData.wayland) tb.modelData.wayland.activate()
                }
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    color: tb.focused ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
                         : Qt.rgba(1, 1, 1, tb.containsMouse ? 0.14 : 0.06)
                    border.width: tb.focused ? 1 : 0
                    border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.45)
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }
                Row {
                    id: tbRow
                    anchors.centerIn: parent
                    spacing: Theme.px(5)
                    IconImage {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: Theme.px(14)
                        source: Quickshell.iconPath(tb.entry?.icon ?? tb.appId.toLowerCase(), "application-x-executable")
                    }
                    Text {
                        visible: tb.focused && tb.label !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: tb.label.length > 14 ? tb.label.slice(0, 13) + "…" : tb.label
                        color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold }
                    }
                }
            }
        }
    }
}
