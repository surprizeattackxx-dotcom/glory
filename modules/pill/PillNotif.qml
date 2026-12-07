import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Notification island: the pill grows a card for the newest notification.
// Click = run its default action (via Noctalia), right-click = dismiss, hover = keep it up.
// A thin timer line runs along the bottom; "+N" shows how many are queued behind it.
MouseArea {
    id: root
    readonly property var n: Notifs.current ?? lastN
    property var lastN: ({ app: "", icon: "", title: "", body: "", urgency: 1, image: "" })
    onNChanged: if (Notifs.current) lastN = Notifs.current
    readonly property color tint: n.urgency >= 2 ? Theme.error : Notifs.accentFor(n.app)
    readonly property string iconSrc: n.image !== "" ? (n.image.startsWith("/") ? "file://" + n.image : n.image)
                                    : n.icon !== "" ? (n.icon.startsWith("/") ? "file://" + n.icon : Quickshell.iconPath(n.icon, true))
                                    : Quickshell.iconPath(n.app.toLowerCase().replace(/\s+/g, "-"), true)
    implicitWidth: Math.min(Theme.px(520), Math.max(Theme.px(320), textCol.implicitWidth + Theme.px(100)))
    implicitHeight: Theme.px(34) + textCol.implicitHeight + Theme.px(18)
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onContainsMouseChanged: Notifs.hold = containsMouse
    onClicked: m => { if (m.button === Qt.RightButton) Notifs.dismiss(); else Notifs.invoke() }

    // new one arriving: nudge
    property real nudge: 0
    Connections { target: Notifs; function onSerialChanged() { bump.restart() } }
    NumberAnimation { id: bump; target: root; property: "nudge"; from: 1; to: 0; duration: 420; easing.type: Easing.OutElastic; easing.amplitude: 1.1; easing.period: 0.5 }

    Row {
        anchors { left: parent.left; leftMargin: Theme.px(16); right: parent.right; rightMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(12)
        scale: 1 + 0.03 * root.nudge
        Rectangle {
            id: badge
            width: Theme.px(40); height: width; radius: Theme.px(13)
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.16)
            ClippingRectangle {
                anchors.fill: parent; radius: parent.radius; color: "transparent"
                Image { id: ico; anchors.fill: parent; anchors.margins: root.n.image !== "" ? 0 : Theme.px(6); source: root.iconSrc
                    fillMode: root.n.image !== "" ? Image.PreserveAspectCrop : Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(96, 96)
                    visible: status === Image.Ready }
            }
            Glyph { anchors.centerIn: parent; visible: ico.status !== Image.Ready; text: root.n.urgency >= 2 ? "\uf071" : "\uf0f3"; size: Theme.px(16); color: root.tint }
        }
        Column {
            id: textCol
            width: parent.width - badge.width - parent.spacing - (act.visible ? act.width + parent.spacing : 0) - (more.visible ? more.width + parent.spacing : 0)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(2)
            Text { text: root.n.app.toUpperCase(); color: root.tint; elide: Text.ElideRight; width: parent.width
                font { family: Theme.fontMono; pixelSize: Theme.px(9); letterSpacing: Theme.px(1.2) } }
            Text { text: root.n.title; color: Theme.pillText; elide: Text.ElideRight; width: parent.width
                font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
            Text { visible: root.n.body !== ""; text: root.n.body; color: Qt.rgba(1, 1, 1, 0.72); width: parent.width
                wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                font { family: Theme.fontMono; pixelSize: Theme.px(10.5) } }
        }
        Repeater {
            model: Notifs.otherActions(root.n)
            delegate: Rectangle {
                id: ex
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                width: et.implicitWidth + Theme.px(18); height: Theme.px(24); radius: height / 2
                color: Qt.rgba(1, 1, 1, exm.containsMouse ? 0.16 : 0.08)
                Text { id: et; anchors.centerIn: parent; text: ex.modelData.label; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold } }
                MouseArea { id: exm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.invoke(ex.modelData.key) }
            }
        }
        Rectangle {
            id: act
            readonly property var a: Notifs.defaultOf(root.n)
            visible: a !== null
            anchors.verticalCenter: parent.verticalCenter
            width: at.implicitWidth + Theme.px(18); height: Theme.px(24); radius: height / 2
            color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, root.containsMouse ? 0.34 : 0.2)
            Behavior on color { ColorAnimation { duration: 120 } }
            Text { id: at; anchors.centerIn: parent; text: act.a ? (act.a.label || "Open") : ""; color: root.tint; font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold } }
        }
        Rectangle {
            id: more
            visible: Notifs.count > 0
            anchors.verticalCenter: parent.verticalCenter
            width: mt.implicitWidth + Theme.px(12); height: Theme.px(20); radius: height / 2
            color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.2)
            Text { id: mt; anchors.centerIn: parent; text: "+" + Notifs.count; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } }
        }
    }
    // time left
    Rectangle {
        anchors { left: parent.left; leftMargin: Theme.px(18); bottom: parent.bottom; bottomMargin: Theme.px(7) }
        height: Theme.px(2); radius: 1
        color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.55)
        width: (parent.width - Theme.px(36)) * frac
        property real frac: 1
        NumberAnimation on frac { id: drain; running: false; from: 1; to: 0; duration: 1 }
        Connections { target: Notifs; function onSerialChanged() { drain.stop(); drain.duration = Notifs.current ? Notifs.lifeMs(Notifs.current) : 1; drain.from = 1; drain.to = 0; drain.start() } }
        visible: !Notifs.hold
    }
}
