import QtQuick
import QtQuick.Shapes
import qs.core
import qs.components
import qs.services

// Agent permission request (Claude Code hook -> Approvals): what it wants to run,
// a 30 s countdown ring, Deny / Allow. Unanswered = the agent asks in its terminal.
Item {
    id: root
    readonly property var q: Approvals.current
    implicitWidth: Theme.px(480)
    implicitHeight: col.implicitHeight + Theme.px(28)

    component Btn: MouseArea {
        id: b
        property string label: ""
        property color tint: Theme.pillText
        property bool solid: false
        width: Theme.px(96); height: Theme.px(32)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        scale: pressed ? 0.95 : containsMouse ? 1.04 : 1
        Behavior on scale { NumberAnimation { duration: 110 } }
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: b.solid ? b.tint : Theme.wash(b.containsMouse ? 0.12 : 0.07)
        }
        Text {
            anchors.centerIn: parent; text: b.label
            color: b.solid ? Theme.pitch : b.tint
            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold }
        }
    }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(10)

        Item {
            width: parent.width; height: Theme.px(22)
            Row {
                spacing: Theme.px(8)
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    width: Theme.px(8); height: width; radius: width / 2; color: Theme.warn
                    anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity { running: root.visible; loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 600 } NumberAnimation { to: 1; duration: 600 } }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (root.q?.agent ?? "") + " wants to " + (root.q?.tool === "Bash" ? "run" : "use " + (root.q?.tool ?? ""))
                    color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Bold }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "in " + (root.q?.where ?? "")
                    color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(11) }
                }
            }
            // countdown ring + queue size
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.px(6)
                Text {
                    visible: Approvals.queue.length > 1
                    anchors.verticalCenter: parent.verticalCenter
                    text: "+" + (Approvals.queue.length - 1); color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                }
                Item {
                    id: ring
                    width: Theme.px(18); height: width
                    readonly property real frac: Approvals.left(root.q) / Approvals.timeoutMs
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: Theme.wash(0.14); strokeWidth: Theme.px(2); fillColor: "transparent"
                            PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1.5); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                        }
                        ShapePath {
                            strokeColor: ring.frac < 0.25 ? Theme.error : Theme.warn; strokeWidth: Theme.px(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                            PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width / 2 - Theme.px(1.5); radiusY: radiusX; startAngle: -90; sweepAngle: 360 * ring.frac }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: Math.ceil(Approvals.left(root.q) / 1000); color: Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(7) }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: cmd.implicitHeight + Theme.px(16)
            radius: Theme.px(10)
            color: Theme.pitchCard
            Text {
                id: cmd
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.px(10) }
                text: root.q?.text ?? ""
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 5
                elide: Text.ElideRight
                color: Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(12) }
            }
        }

        Row {
            anchors.right: parent.right
            spacing: Theme.px(8)
            Btn { label: "Deny"; tint: Theme.error; onClicked: if (root.q) Approvals.answer(root.q.id, "deny") }
            Btn { label: "Allow"; tint: Theme.pillText; solid: true; onClicked: if (root.q) Approvals.answer(root.q.id, "allow") }
        }
    }
}
