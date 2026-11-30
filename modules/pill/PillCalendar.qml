import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Calendar: a month grid with dots on busy days, and the agenda of the selected day.
// Arrows move, PageUp/PageDown change month, T = today, wheel = month, Esc closes.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(640)
    implicitHeight: Theme.px(400)

    readonly property date today: new Date(Cal.now)
    property date sel: new Date()
    property date month: new Date(sel.getFullYear(), sel.getMonth(), 1)
    readonly property bool mon: Config.s.weekMon
    onActiveChanged: if (active) { sel = new Date(); month = new Date(sel.getFullYear(), sel.getMonth(), 1); Cal.refresh(); forceActiveFocus() }
    function shift(n) { month = new Date(month.getFullYear(), month.getMonth() + n, 1) }
    function pick(d) { sel = d; if (d.getMonth() !== month.getMonth() || d.getFullYear() !== month.getFullYear()) month = new Date(d.getFullYear(), d.getMonth(), 1) }
    function moveDays(n) { pick(new Date(sel.getFullYear(), sel.getMonth(), sel.getDate() + n)) }
    function same(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
    // first cell of the grid: the week start on or before the 1st
    readonly property date gridStart: { const f = month, off = (f.getDay() - (mon ? 1 : 0) + 7) % 7; return new Date(f.getFullYear(), f.getMonth(), 1 - off) }

    Keys.onEscapePressed: done()
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Left) moveDays(-1)
        else if (e.key === Qt.Key_Right) moveDays(1)
        else if (e.key === Qt.Key_Up) moveDays(-7)
        else if (e.key === Qt.Key_Down) moveDays(7)
        else if (e.key === Qt.Key_PageUp) shift(-1)
        else if (e.key === Qt.Key_PageDown) shift(1)
        else if (e.key === Qt.Key_T) pick(new Date())
        else return
        e.accepted = true
    }

    // ---- month ----
    Item {
        id: monthCol
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Theme.px(16) }
        width: Theme.px(340)
        Item {
            id: hd
            width: parent.width; height: Theme.px(28)
            Text { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatDate(root.month, "MMMM yyyy"); color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.px(4)
                Repeater {
                    model: [{ t: "\uf053", f: -1 }, { t: "today", f: 0 }, { t: "\uf054", f: 1 }]
                    delegate: MouseArea {
                        required property var modelData
                        width: modelData.f === 0 ? tl.implicitWidth + Theme.px(16) : Theme.px(26); height: Theme.px(24)
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.f === 0 ? root.pick(new Date()) : root.shift(modelData.f)
                        Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, parent.containsMouse ? 0.12 : 0.05) }
                        Text { id: tl; anchors.centerIn: parent; text: modelData.t; color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(modelData.f === 0 ? 10.5 : 10) } }
                    }
                }
            }
        }
        Row {
            id: wk
            anchors.top: hd.bottom; anchors.topMargin: Theme.px(10)
            Repeater {
                model: 7
                delegate: Text { required property int index
                    width: monthCol.width / 7; horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName((index + (root.mon ? 1 : 0)) % 7, Locale.ShortFormat).slice(0, 2).toUpperCase()
                    color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1) } }
            }
        }
        Grid {
            id: grid
            anchors.top: wk.bottom; anchors.topMargin: Theme.px(6)
            columns: 7
            Repeater {
                model: 42
                delegate: MouseArea {
                    id: cell
                    required property int index
                    readonly property date d: new Date(root.gridStart.getFullYear(), root.gridStart.getMonth(), root.gridStart.getDate() + index)
                    readonly property bool inMonth: d.getMonth() === root.month.getMonth()
                    readonly property bool isToday: root.same(d, root.today)
                    readonly property bool isSel: root.same(d, root.sel)
                    readonly property int n: Cal.countOn(d)
                    width: monthCol.width / 7; height: Theme.px(44)
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.pick(d)
                    Rectangle { anchors.centerIn: parent; width: Theme.px(34); height: width; radius: width / 2
                        color: cell.isToday ? Theme.primary : (cell.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                        border.width: cell.isSel && !cell.isToday ? Theme.px(1.5) : 0; border.color: Theme.primary
                        Behavior on color { ColorAnimation { duration: 100 } } }
                    Text { anchors.centerIn: parent; anchors.verticalCenterOffset: -Theme.px(2); text: cell.d.getDate()
                        color: cell.isToday ? Theme.inkOnPrimary : (cell.inMonth ? Theme.pillText : Qt.rgba(1, 1, 1, 0.28))
                        font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: cell.isToday || cell.isSel ? Font.Bold : Font.Normal } }
                    Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(3) } spacing: Theme.px(2)
                        Repeater { model: Math.min(3, cell.n)
                            delegate: Rectangle { width: Theme.px(4); height: width; radius: width / 2; color: cell.isToday ? Theme.inkOnPrimary : Theme.primary; opacity: cell.inMonth ? 1 : 0.4 } } }
                }
            }
        }
        WheelHandler { onWheel: e => root.shift(e.angleDelta.y > 0 ? -1 : 1) }
    }
    Rectangle { anchors { left: monthCol.right; leftMargin: Theme.px(14); top: parent.top; bottom: parent.bottom; topMargin: Theme.px(18); bottomMargin: Theme.px(18) } width: 1; color: Qt.rgba(1, 1, 1, 0.08) }

    // ---- the selected day ----
    Item {
        anchors { left: monthCol.right; leftMargin: Theme.px(30); right: parent.right; rightMargin: Theme.px(16); top: parent.top; bottom: parent.bottom; topMargin: Theme.px(16); bottomMargin: Theme.px(16) }
        id: day
        readonly property var evs: Cal.onDay(root.sel)
        Column {
            id: dh
            width: parent.width; spacing: Theme.px(2)
            Text { text: root.same(root.sel, root.today) ? "Today" : Qt.formatDate(root.sel, "dddd"); color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
            Text { text: Qt.formatDate(root.sel, "MMMM d") + (day.evs.length ? "  ·  " + day.evs.length + (day.evs.length === 1 ? " event" : " events") : "")
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10.5) } }
        }
        ListView {
            anchors { left: parent.left; right: parent.right; top: dh.bottom; topMargin: Theme.px(12); bottom: parent.bottom }
            clip: true; spacing: Theme.px(6)
            id: agenda
            model: day.evs
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: ev
                required property var modelData
                readonly property bool live: !modelData.allDay && modelData.start <= Cal.now && modelData.end > Cal.now
                width: ListView.view.width; height: Math.max(Theme.px(50), tcol.implicitHeight + Theme.px(14))
                Rectangle { anchors.fill: parent; radius: Theme.px(11); color: Qt.rgba(1, 1, 1, ev.live ? 0.09 : 0.045) }
                readonly property color tone: ev.modelData.color !== "" ? Qt.color(ev.modelData.color) : Theme.primary
                MouseArea { anchors.fill: parent; enabled: (ev.modelData.url ?? "") !== ""; cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["xdg-open", ev.modelData.url]) }
                Rectangle { width: Theme.px(3); radius: 2; color: ev.live ? ev.tone : Qt.rgba(ev.tone.r, ev.tone.g, ev.tone.b, 0.7)
                    anchors { left: parent.left; leftMargin: Theme.px(7); top: parent.top; bottom: parent.bottom; topMargin: Theme.px(9); bottomMargin: Theme.px(9) } }
                Column {
                    id: tcol
                    anchors { left: parent.left; leftMargin: Theme.px(20); right: parent.right; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(2)
                    Text { width: parent.width; text: ev.modelData.title; color: Theme.pillText; elide: Text.ElideRight; font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold } }
                    Text { width: parent.width; text: Cal.span(ev.modelData) + (ev.live ? "  ·  now" : ""); color: ev.live ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    Text { visible: (ev.modelData.cal ?? "") !== ""; width: parent.width; text: (ev.modelData.cal ?? "") + ((ev.modelData.url ?? "") !== "" ? "  ·  click to join" : ""); color: ev.tone; elide: Text.ElideRight; font { family: Theme.fontMono; pixelSize: Theme.px(9.5) } }
                    Text { visible: ev.modelData.loc !== ""; width: parent.width; text: ev.modelData.loc; color: Theme.pillDim; elide: Text.ElideRight; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                }
            }
            Text {
                visible: day.evs.length === 0
                width: agenda.width; wrapMode: Text.WordWrap; lineHeight: 1.3
                text: !Cal.hasSource ? (Cal.viaNoctalia ? (Cal.error || "waiting for Noctalia's calendar…") : "No calendar linked yet.\n\nSettings → Activities → Calendar.")
                    : Cal.loading ? "loading…" : Cal.error ? Cal.error : "Nothing on."
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true }
            }
        }
    }
}
