import QtQuick
import qs.core
import qs.components
import qs.services

// "Keep these changes?" with a countdown ring. Enter keeps, Esc (or closing) reverts.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(480)
    implicitHeight: Theme.px(130) + Math.min(5, Confirm.req?.lines.length ?? 0) * Theme.px(20)
    onActiveChanged: if (active) forceActiveFocus()
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) Confirm.decide(true)
        else if (e.key === Qt.Key_Escape) Confirm.decide(false)
        else return
        e.accepted = true
    }

    Row {
        anchors { fill: parent; margins: Theme.px(22) }
        spacing: Theme.px(18)
        Item {
            width: Theme.px(56); height: width; anchors.verticalCenter: parent.verticalCenter
            Canvas {
                id: ring
                anchors.fill: parent
                readonly property real frac: Confirm.req ? Confirm.left / Math.max(1, Confirm.req.seconds) : 0
                onFracChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.clearRect(0, 0, width, height)
                    c.lineWidth = Theme.px(4); c.lineCap = "round"
                    c.strokeStyle = "rgba(255,255,255,0.12)"; c.beginPath(); c.arc(width / 2, height / 2, width / 2 - 4, 0, Math.PI * 2); c.stroke()
                    c.strokeStyle = Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 1)
                    c.beginPath(); c.arc(width / 2, height / 2, width / 2 - 4, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac); c.stroke()
                }
            }
            Text { anchors.centerIn: parent; text: Confirm.left; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(18); weight: Font.Bold } }
        }
        Column {
            width: parent.width - Theme.px(74)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(5)
            Text { width: parent.width; elide: Text.ElideRight; text: Confirm.req?.title ?? ""; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } }
            Repeater {
                model: (Confirm.req?.lines ?? []).slice(0, 5)
                delegate: Text { required property string modelData; width: parent.width; elide: Text.ElideRight; text: "• " + modelData; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            }
            Row {
                spacing: Theme.px(8); topPadding: Theme.px(6)
                MouseArea { width: kt.implicitWidth + Theme.px(28); height: Theme.px(28); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Confirm.decide(true)
                    Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, parent.containsMouse ? 0.4 : 0.26) }
                    Text { id: kt; anchors.centerIn: parent; text: "Keep  ⏎"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold } } }
                MouseArea { width: rt.implicitWidth + Theme.px(28); height: Theme.px(28); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Confirm.decide(false)
                    Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, parent.containsMouse ? 0.14 : 0.07) }
                    Text { id: rt; anchors.centerIn: parent; text: "Revert  esc"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Bold } } }
            }
        }
    }
}
