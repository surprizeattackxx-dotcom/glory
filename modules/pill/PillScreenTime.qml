import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Screen time: the day's total and a bar per app on the left, the last 7 days on the right (click a day to look at it).
// Counts the focused app while you're not idle. Left/Right change day, Esc closes.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(640)
    implicitHeight: Theme.px(400)
    property int off: 0                              // 0 = today
    onActiveChanged: if (active) { off = 0; forceActiveFocus() }
    Keys.onEscapePressed: done()
    Keys.onLeftPressed: off = Math.min(6, off + 1)
    Keys.onRightPressed: off = Math.max(0, off - 1)

    readonly property var list: { ScreenTime.rev; return ScreenTime.apps(off) }
    readonly property real tot: { ScreenTime.rev; return ScreenTime.total(off) }
    readonly property var week: { ScreenTime.rev; const o = []; for (let i = 6; i >= 0; i--) o.push({ off: i, sec: ScreenTime.total(i), label: Qt.locale().dayName(new Date(Date.now() - i * 86400000).getDay(), Locale.ShortFormat) }); return o }
    readonly property real weekMax: Math.max(1, ...week.map(w => w.sec))
    readonly property real avg: { let t = 0, n = 0; for (const w of week) if (w.sec > 0) { t += w.sec; n++ } return n ? t / n : 0 }

    Item {
        anchors { fill: parent; margins: Theme.px(22) }

        // ---- left: total + apps ----
        Column {
            id: leftCol
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.width * 0.58
            spacing: Theme.px(10)
            Text { text: root.off === 0 ? "TODAY" : root.off === 1 ? "YESTERDAY" : Qt.formatDate(new Date(Date.now() - root.off * 86400000), "dddd d MMM").toUpperCase()
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(2) } }
            Text { text: root.tot > 0 ? ScreenTime.fmt(root.tot) : "—"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(40); weight: Font.Bold } }
            Text { visible: ScreenTime.now !== "" && root.off === 0; text: "now: " + ScreenTime.now; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
            Item { width: 1; height: Theme.px(2) }

            Repeater {
                model: root.list.slice(0, 7)
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: leftCol.width; height: Theme.px(30)
                    IconImage {
                        id: ic
                        x: 0; anchors.verticalCenter: parent.verticalCenter
                        implicitSize: Theme.px(20)
                        source: Quickshell.iconPath(row.modelData.name.toLowerCase().replace(/ /g, "-"), true) || Quickshell.iconPath(row.modelData.name.toLowerCase(), "application-x-executable")
                    }
                    Text { x: Theme.px(28); y: 0; text: row.modelData.name; color: Theme.pillText; elide: Text.ElideRight; width: parent.width - Theme.px(90)
                        font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium } }
                    Text { anchors.right: parent.right; y: 0; text: ScreenTime.fmt(row.modelData.sec); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                    Rectangle { x: Theme.px(28); y: Theme.px(18); width: parent.width - Theme.px(28); height: Theme.px(5); radius: height / 2; color: Qt.rgba(1, 1, 1, 0.07)
                        Rectangle { width: parent.width * (row.modelData.sec / (root.list[0]?.sec || 1)); height: parent.height; radius: height / 2
                            color: Theme.primary; opacity: 1 - row.index * 0.1
                            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } } }
                    }
                }
            }
            Text { visible: root.list.length === 0; text: "nothing counted for this day yet"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true } }
        }

        // ---- right: the week ----
        Column {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: parent.width * 0.38
            spacing: Theme.px(10)
            Text { text: "LAST 7 DAYS"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(2) } }
            Item {
                width: parent.width; height: Theme.px(190)
                Repeater {
                    model: root.week
                    delegate: Item {
                        id: wd
                        required property var modelData
                        required property int index
                        readonly property bool cur: modelData.off === root.off
                        x: index * (parent.width / 7); width: parent.width / 7; height: parent.height
                        Rectangle {
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: lbl.top; bottomMargin: Theme.px(6) }
                            width: parent.width * 0.6; radius: width / 3
                            height: Math.max(Theme.px(3), (parent.height - Theme.px(36)) * (wd.modelData.sec / root.weekMax))
                            color: wd.cur ? Theme.primary : Qt.rgba(1, 1, 1, wm.containsMouse ? 0.3 : 0.16)
                            Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                        Text { id: lbl; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: wd.modelData.label.slice(0, 2)
                            color: wd.cur ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: wd.cur ? Font.Bold : Font.Normal } }
                        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.off = wd.modelData.off }
                    }
                }
            }
            Text { text: root.avg > 0 ? "daily average  " + ScreenTime.fmt(root.avg) : ""; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }
    }
}
