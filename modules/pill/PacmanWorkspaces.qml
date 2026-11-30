import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.services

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
    property bool scared: false
    Timer { id: scareT; interval: 2600; onTriggered: pac.scared = false }
    onActiveChanged: { scared = true; scareT.restart(); goLeft = active < prev; dist = Math.max(1, Math.abs(active - prev)); prev = active }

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
            // ghost: haunts a workspace that has windows
            Item {
                id: ghost
                visible: Config.s.ghosts && cell.full && cell.index !== pac.active
                width: Theme.px(14); height: Theme.px(14)
                anchors.centerIn: parent
                readonly property color body: pac.scared ? "#2b4bff" : ["#ff3b3b", "#ffb8ff", "#3be8ff", "#ffb852"][cell.index % 4]
                SequentialAnimation on anchors.verticalCenterOffset {
                    loops: Animation.Infinite; running: ghost.visible && Motion.scale > 0
                    NumberAnimation { to: -Theme.px(1.5); duration: 600 + cell.index * 70; easing.type: Easing.InOutSine }
                    NumberAnimation { to: Theme.px(1.5); duration: 600 + cell.index * 70; easing.type: Easing.InOutSine }
                }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: ghost.body; strokeColor: "transparent"
                        startX: 0; startY: ghost.height
                        PathLine { x: 0; y: ghost.height * 0.45 }
                        PathArc { x: ghost.width; y: ghost.height * 0.45; radiusX: ghost.width / 2; radiusY: ghost.height * 0.45 }
                        PathLine { x: ghost.width; y: ghost.height }
                        PathLine { x: ghost.width * 0.83; y: ghost.height * 0.82 }
                        PathLine { x: ghost.width * 0.66; y: ghost.height }
                        PathLine { x: ghost.width * 0.5; y: ghost.height * 0.82 }
                        PathLine { x: ghost.width * 0.33; y: ghost.height }
                        PathLine { x: ghost.width * 0.17; y: ghost.height * 0.82 }
                        PathLine { x: 0; y: ghost.height }
                    }
                }
                // eyes look toward Pac-Man
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        required property int index
                        visible: !pac.scared
                        x: ghost.width * (0.18 + index * 0.38); y: ghost.height * 0.28
                        width: ghost.width * 0.26; height: width * 1.15; radius: width / 2; color: "white"
                        Rectangle { width: parent.width * 0.55; height: width; radius: width / 2; color: "#1f3bff"
                            anchors.verticalCenter: parent.verticalCenter
                            x: cell.index > pac.active ? 0 : parent.width - width }
                    }
                }
                Text { visible: pac.scared; anchors.centerIn: parent; anchors.verticalCenterOffset: -Theme.px(1)
                    text: "··"; color: "#ffd0c0"; font.pixelSize: Theme.px(9); font.bold: true }
            }
            Rectangle {
                anchors.centerIn: parent
                visible: cell.index !== pac.active && !ghost.visible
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
