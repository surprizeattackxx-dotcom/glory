import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.core

// Pac-Man workspaces: one dot per workspace (bigger = has windows), Pac-Man chomps
// over to the active one, dots behind him are eaten. Idea: serpantinum PacmanFace
// (AGPL; reimplemented from scratch).
Item {
    id: pac
    required property string screenName
    readonly property var ws: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === screenName).sort((a, b) => a.id - b.id)
    readonly property int active: Math.max(0, ws.findIndex(w => w.active))
    readonly property real slot: Theme.px(20)
    readonly property real size: Theme.px(17)
    width: Math.max(1, ws.length) * slot
    height: Theme.px(22)

    property int prev: 0
    property bool goLeft: false
    property int dist: 1
    onActiveChanged: { goLeft = active < prev; dist = Math.max(1, Math.abs(active - prev)); prev = active }

    Repeater {
        model: pac.ws
        delegate: MouseArea {
            id: cell
            required property var modelData
            required property int index
            readonly property bool full: modelData.toplevels.values.length > 0
            readonly property bool eaten: pac.goLeft ? index > pac.active : index < pac.active
            x: index * pac.slot; width: pac.slot; height: pac.height
            cursorShape: Qt.PointingHandCursor
            onClicked: modelData.activate()
            Rectangle {
                anchors.centerIn: parent
                visible: cell.index !== pac.active
                width: cell.full ? Theme.px(7) : Theme.px(4); height: width; radius: width / 2
                color: cell.full ? "#ffb8ae" : "#f5d2c8"
                opacity: cell.eaten ? 0.22 : 0.95
                Behavior on opacity { NumberAnimation { duration: 250 } }
            }
        }
    }

    Item {
        id: man
        width: pac.size; height: pac.size
        anchors.verticalCenter: parent.verticalCenter
        x: pac.active * pac.slot + (pac.slot - width) / 2
        Behavior on x { NumberAnimation { id: walk; duration: Motion.ms(170) * pac.dist; easing.type: Easing.Linear } }
        property real mouth: 30            // half-angle of the mouth, degrees
        SequentialAnimation on mouth {
            loops: Animation.Infinite
            running: Motion.scale > 0
            NumberAnimation { to: 3; duration: walk.running ? 90 : 260; easing.type: Easing.InOutSine }
            NumberAnimation { to: 38; duration: walk.running ? 90 : 260; easing.type: Easing.InOutSine }
            PauseAnimation { duration: walk.running ? 0 : 500 }
        }
        transform: Scale { origin.x: man.width / 2; xScale: pac.goLeft ? -1 : 1 }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#ffd23f"
                strokeColor: "transparent"
                startX: man.width / 2; startY: man.height / 2
                PathAngleArc { centerX: man.width / 2; centerY: man.height / 2; radiusX: man.width / 2; radiusY: man.height / 2
                    startAngle: man.mouth; sweepAngle: 360 - man.mouth * 2; moveToStart: false }
                PathLine { x: man.width / 2; y: man.height / 2 }
            }
        }
        Rectangle { x: man.width * 0.5; y: man.height * 0.18; width: Theme.px(2.4); height: width; radius: width / 2; color: "#1a1a1a" }
    }
}
