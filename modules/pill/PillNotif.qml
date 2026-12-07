import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Notification island: the pill grows a card for the newest notification.
// Click = run its default/only action (or use the action buttons), right-click = hide/dismiss, hover = keep it up.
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
    readonly property var allActs: { void Notifs.liveRev; return Notifs.actionsOf(root.n) }
    readonly property var singleDefault: allActs.length === 1 && (allActs[0].key === "default" || allActs[0].key === "__focus__") ? allActs[0] : null
    readonly property bool multiBar: allActs.length > 0 && !singleDefault
    implicitWidth: multiBar ? Theme.px(480) : Math.min(Theme.px(520), Math.max(Theme.px(320), textCol.implicitWidth + Theme.px(100)))
    implicitHeight: Math.max(Theme.px(66), contentCol.implicitHeight + Theme.px(28))
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: (!multiBar || Notifs.hasDefaultOrSingle(root.n)) ? Qt.PointingHandCursor : Qt.ArrowCursor
    HoverHandler { id: holdHover; onHoveredChanged: Notifs.hold = hovered }
    onClicked: m => { if (m.button === Qt.RightButton) Notifs.dismiss(); else Notifs.invoke() }

    // new one arriving: nudge
    property real nudge: 0
    Connections { target: Notifs; function onSerialChanged() { bump.restart() } }
    NumberAnimation { id: bump; target: root; property: "nudge"; from: 1; to: 0; duration: 420; easing.type: Easing.OutElastic; easing.amplitude: 1.1; easing.period: 0.5 }

    Column {
        id: contentCol
        anchors { left: parent.left; leftMargin: Theme.px(16); right: parent.right; rightMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(8)
        scale: 1 + 0.03 * root.nudge

        Row {
            width: parent.width
            spacing: Theme.px(12)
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
                Text { visible: root.n.body !== ""; text: root.n.body; color: Theme.wash(0.72); width: parent.width
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                    font { family: Theme.fontMono; pixelSize: Theme.px(10.5) } }
            }
            Rectangle {
                id: act
                visible: root.singleDefault !== null
                anchors.verticalCenter: parent.verticalCenter
                width: at.implicitWidth + Theme.px(18); height: Theme.px(24); radius: height / 2
                color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, root.containsMouse ? 0.34 : 0.2)
                Behavior on color { ColorAnimation { duration: 120 } }
                Text { id: at; anchors.centerIn: parent; text: root.singleDefault ? (root.singleDefault.label || "Open") : ""; color: root.tint; font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold } }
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

        Flow {
            visible: root.multiBar
            width: parent.width
            leftPadding: badge.width + Theme.px(12)
            spacing: Theme.px(6)
            Repeater {
                model: root.multiBar ? root.allActs : []
                delegate: Rectangle {
                    id: ex
                    required property var modelData
                    required property int index
                    readonly property bool isDeny: /^(deny|reject|decline|block|cancel|dismiss)$/i.test(String(ex.modelData.label ?? "").trim())
                    readonly property bool isPrimary: !isDeny && (ex.modelData.key === "default" || ex.index === 0)
                    width: Math.min(parent.width - parent.leftPadding, et.implicitWidth + Theme.px(20))
                    height: Theme.px(24); radius: height / 2
                    color: isDeny
                        ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, exm.containsMouse ? 0.3 : 0.14)
                        : isPrimary
                            ? Qt.rgba(root.tint.r, root.tint.g, root.tint.b, exm.containsMouse ? 0.34 : 0.2)
                            : Theme.wash(exm.containsMouse ? 0.18 : 0.08)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Text {
                        id: et
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - Theme.px(12))
                        elide: Text.ElideRight
                        text: ex.modelData.label
                        color: ex.isDeny ? Theme.error : (ex.isPrimary ? root.tint : Theme.pillText)
                        font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold }
                    }
                    MouseArea {
                        id: exm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.invoke(ex.modelData.key)
                    }
                }
            }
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
