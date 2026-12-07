import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Notification centre: everything GLORY has seen, newest first, by day. Type to filter.
// Opening it marks everything read. Noctalia keeps its own history; "clear all" clears both.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(540)
    implicitHeight: Theme.px(560)
    property string query: ""
    property string only: ""            // filter to one app
    property string openId: ""          // expanded entry
    onActiveChanged: if (active) { query = ""; only = ""; openId = ""; Notifs.markRead(); forceActiveFocus() }
    Keys.onEscapePressed: { if (query || only) { query = ""; only = "" } else done() }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Backspace) query = query.slice(0, -1)
        else if (!(e.modifiers & Qt.ControlModifier) && e.text.length === 1 && /[\w\-. ]/.test(e.text)) query += e.text
        else return
        e.accepted = true
    }

    function dayOf(t) {
        const d = new Date(t), n = new Date()
        const a = new Date(d.getFullYear(), d.getMonth(), d.getDate()), b = new Date(n.getFullYear(), n.getMonth(), n.getDate())
        const diff = Math.round((b - a) / 86400000)
        return diff <= 0 ? "Today" : diff === 1 ? "Yesterday" : Qt.formatDate(d, "ddd d MMM")
    }
    function ago(t) {
        const m = Math.floor((Date.now() - t) / 60000)
        return m < 1 ? "now" : m < 60 ? m + "m" : m < 1440 ? Math.floor(m / 60) + "h" : Qt.formatTime(new Date(t), "h:mm ap")
    }
    readonly property var apps: {
        const c = {}
        for (const n of Notifs.history) c[n.app] = (c[n.app] ?? 0) + 1
        return Object.keys(c).sort((a, b) => c[b] - c[a]).slice(0, 6).map(a => ({ app: a, n: c[a] }))
    }
    readonly property var rows: {
        const q = query.toLowerCase()
        return Notifs.history.filter(n => (!only || n.app === only)
            && (!q || (n.title + " " + n.body + " " + n.app).toLowerCase().indexOf(q) >= 0))
            .map(n => Object.assign({ day: dayOf(n.t) }, n))
    }

    Column {
        anchors { fill: parent; margins: Theme.px(16) }
        spacing: Theme.px(10)

        // header
        Item {
            width: parent.width; height: Theme.px(26)
            Text { id: ttl; text: "Notifications"; color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } }
            Text { anchors { left: ttl.right; leftMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
                text: root.rows.length + (root.rows.length === 1 ? " item" : " items"); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.px(8)
                // do not disturb
                MouseArea {
                    width: dl.implicitWidth + Theme.px(22); height: Theme.px(24)
                    cursorShape: Qt.PointingHandCursor; hoverEnabled: true
                    onClicked: Desk.setDnd(!Desk.dnd)
                    Rectangle { anchors.fill: parent; radius: height / 2
                        color: Desk.dnd ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.2) : Theme.wash(parent.containsMouse ? 0.1 : 0.05) }
                    Row { anchors.centerIn: parent; spacing: Theme.px(6)
                        Glyph { text: Desk.dnd ? "\uf1f6" : "\uf0f3"; size: Theme.px(10); color: Desk.dnd ? Theme.primary : Theme.pillDim; anchors.verticalCenter: parent.verticalCenter }
                        Text { id: dl; text: Desk.dnd ? "silent" : "on"; color: Desk.dnd ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } } }
                }
                MouseArea {
                    visible: Notifs.history.length > 0
                    width: cl.implicitWidth + Theme.px(22); height: Theme.px(24)
                    cursorShape: Qt.PointingHandCursor; hoverEnabled: true
                    onClicked: Notifs.clearAll()
                    Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, parent.containsMouse ? 0.25 : 0.1) }
                    Text { id: cl; anchors.centerIn: parent; text: "clear all"; color: Theme.error; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                }
            }
        }

        // search + app filter
        Rectangle {
            width: parent.width; height: Theme.px(34); radius: Theme.px(10)
            color: Theme.pitchCard; border.width: 1; border.color: root.query ? Theme.primary : Theme.wash(0.10)
            Row { anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter } spacing: Theme.px(8)
                Glyph { text: "\uf002"; size: Theme.px(11); color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter }
                Text { text: root.query || "type to search"; color: root.query ? Theme.pillText : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(12) }
                    anchors.verticalCenter: parent.verticalCenter } }
        }
        Flow {
            visible: root.apps.length > 1
            width: parent.width; spacing: Theme.px(6)
            Repeater {
                model: root.apps
                delegate: MouseArea {
                    required property var modelData
                    width: al.implicitWidth + Theme.px(18); height: Theme.px(22)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.only = root.only === modelData.app ? "" : modelData.app
                    Rectangle { anchors.fill: parent; radius: height / 2
                        color: root.only === modelData.app ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Theme.wash(0.06) }
                    Text { id: al; anchors.centerIn: parent; text: modelData.app + "  " + modelData.n
                        color: root.only === modelData.app ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                }
            }
        }

        ListView {
            id: list
            width: parent.width
            height: parent.height - y
            clip: true
            spacing: Theme.px(3)
            model: root.rows
            boundsBehavior: Flickable.StopAtBounds
            flickDeceleration: 4000; maximumFlickVelocity: 9000
            section.property: "day"
            section.delegate: Text { width: list.width; height: Theme.px(26); verticalAlignment: Text.AlignBottom; bottomPadding: Theme.px(3)
                text: section.toUpperCase(); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.4) } }
            remove: Transition { NumberAnimation { properties: "opacity,scale"; to: 0; duration: 140 } }
            displaced: Transition { NumberAnimation { properties: "y"; duration: 180; easing.type: Easing.OutCubic } }
            delegate: Item {
                id: it
                required property var modelData
                readonly property bool opened: root.openId === String(modelData.id)
                readonly property color tint: modelData.urgency >= 2 ? Theme.error : Notifs.accentFor(modelData.app)
                readonly property var liveActs: { void Notifs.liveRev; return Notifs.actionsOf(it.modelData) }
                readonly property bool canClickCard: { void Notifs.liveRev; return Notifs.hasDefaultOrSingle(it.modelData) }
                readonly property bool canFocus: it.liveActs.length === 0 && Notifs.findWindow(it.modelData) !== null
                readonly property bool showOpenBtn: it.canFocus && (it.opened || Notifs.isCall(it.modelData))
                width: list.width; height: Math.max(Theme.px(54), col.implicitHeight + Theme.px(16))
                HoverHandler { id: hv }
                Rectangle {
                    anchors.fill: parent; radius: Theme.px(11)
                    color: Theme.wash(hv.hovered ? 0.07 : (it.opened ? 0.05 : 0.025))
                    border.width: it.liveActs.length > 0 ? 1 : 0
                    border.color: Qt.rgba(it.tint.r, it.tint.g, it.tint.b, 0.28)
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (it.canClickCard) {
                            if (Notifs.invokeFor(it.modelData)) root.done()
                        } else {
                            root.openId = it.opened ? "" : String(it.modelData.id)
                        }
                    }
                }
                Rectangle { visible: !it.modelData.read; width: Theme.px(6); height: width; radius: width / 2; color: it.tint
                    anchors { left: parent.left; leftMargin: Theme.px(3); verticalCenter: parent.verticalCenter } }
                Rectangle {
                    id: bd
                    anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                    width: Theme.px(32); height: width; radius: Theme.px(10)
                    color: Qt.rgba(it.tint.r, it.tint.g, it.tint.b, 0.16)
                    readonly property string src: it.modelData.image !== "" ? (it.modelData.image.startsWith("/") ? "file://" + it.modelData.image : it.modelData.image)
                        : it.modelData.icon !== "" ? (it.modelData.icon.startsWith("/") ? "file://" + it.modelData.icon : Quickshell.iconPath(it.modelData.icon, true))
                        : Quickshell.iconPath(it.modelData.app.toLowerCase().replace(/\s+/g, "-"), true)
                    ClippingRectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"
                        Image { id: ic; anchors.fill: parent; anchors.margins: it.modelData.image !== "" ? 0 : Theme.px(5); source: bd.src; asynchronous: true; sourceSize: Qt.size(64, 64)
                            fillMode: it.modelData.image !== "" ? Image.PreserveAspectCrop : Image.PreserveAspectFit; visible: status === Image.Ready } }
                    Glyph { anchors.centerIn: parent; visible: ic.status !== Image.Ready; text: it.modelData.urgency >= 2 ? "\uf071" : "\uf0f3"; size: Theme.px(13); color: it.tint }
                }
                Column {
                    id: col
                    anchors { left: bd.right; leftMargin: Theme.px(11); right: parent.right; rightMargin: Theme.px(38); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(2)
                    Row { width: parent.width; spacing: Theme.px(8)
                        Text { text: it.modelData.app.toUpperCase(); color: it.tint; font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.1) } }
                        Text { text: root.ago(it.modelData.t); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9) } } }
                    Text { width: parent.width; text: it.modelData.title; color: Theme.pillText; elide: Text.ElideRight; wrapMode: it.opened ? Text.WordWrap : Text.NoWrap
                        font { family: Theme.fontMono; pixelSize: Theme.px(12.5); weight: Font.Bold } }
                    Text { visible: it.modelData.body !== ""; width: parent.width; text: it.modelData.body; color: Theme.wash(0.7)
                        wrapMode: Text.WordWrap; maximumLineCount: it.opened ? 30 : 2; elide: Text.ElideRight; font { family: Theme.fontMono; pixelSize: Theme.px(10.5) } }
                    Flow {
                        visible: it.liveActs.length > 0
                        width: parent.width
                        topPadding: Theme.px(6)
                        spacing: Theme.px(6)
                        Repeater {
                            model: it.liveActs
                            delegate: Rectangle {
                                id: ab
                                required property var modelData
                                required property int index
                                readonly property bool isDeny: /^(deny|reject|decline|block|cancel|dismiss)$/i.test(String(ab.modelData.label ?? "").trim())
                                readonly property bool isPrimary: !isDeny && (ab.modelData.key === "default" || ab.index === 0)
                                width: Math.min(col.width, abt.implicitWidth + Theme.px(20))
                                height: Theme.px(24); radius: height / 2
                                color: isDeny
                                    ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, abm.containsMouse ? 0.3 : 0.14)
                                    : isPrimary
                                        ? Qt.rgba(it.tint.r, it.tint.g, it.tint.b, abm.containsMouse ? 0.34 : 0.2)
                                        : Theme.wash(abm.containsMouse ? 0.18 : 0.08)
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text {
                                    id: abt
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, parent.width - Theme.px(12))
                                    elide: Text.ElideRight
                                    text: ab.modelData.label
                                    color: ab.isDeny ? Theme.error : (ab.isPrimary ? it.tint : Theme.pillText)
                                    font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold }
                                }
                                MouseArea {
                                    id: abm
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const ok = Notifs.invokeFor(it.modelData, ab.modelData.key)
                                        if (ok && (ab.modelData.key === "default" || ab.modelData.key === "__focus__")) root.done()
                                    }
                                }
                            }
                        }
                    }
                    Flow {
                        visible: it.showOpenBtn
                        width: parent.width
                        topPadding: Theme.px(6)
                        spacing: Theme.px(6)
                        Rectangle {
                            width: Math.min(col.width, openT.implicitWidth + Theme.px(20))
                            height: Theme.px(24); radius: height / 2
                            color: Qt.rgba(it.tint.r, it.tint.g, it.tint.b, openM.containsMouse ? 0.34 : 0.18)
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text {
                                id: openT
                                anchors.centerIn: parent
                                text: "Open " + (it.modelData.app || "app")
                                color: it.tint
                                font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold }
                            }
                            MouseArea {
                                id: openM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { if (Notifs.focusWindow(it.modelData)) root.done() }
                            }
                        }
                    }
                }
                MouseArea {
                    anchors { right: parent.right; rightMargin: Theme.px(8); top: parent.top; topMargin: Theme.px(8) }
                    width: Theme.px(22); height: width; visible: hv.hovered
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifs.remove(it.modelData.id)
                    Glyph { anchors.centerIn: parent; text: "\uf00d"; size: Theme.px(10); color: Theme.error }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: root.rows.length === 0
                text: Notifs.history.length ? "nothing matches" : "all quiet"
                color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(12); italic: true }
            }
        }
    }
}
