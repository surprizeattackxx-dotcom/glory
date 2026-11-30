import QtQuick
import QtQuick.Shapes
import qs.core

// December: snow drifting onto the pill and a Santa hat on its end (Settings -> Pill -> Season).
// Sits over the whole pill window; `on` is "festive and the pill is at rest".
Item {
    id: root
    anchors.fill: parent
    property bool on: false
    property Item pill: null
    property Item leftIsland: null          // the side islands, when shown
    property Item rightIsland: null

        Item {
            id: snow
            visible: root.on && Motion.scale > 0
            y: root.pill.y - height + Theme.px(4)
            x: (root.leftIsland.visible ? root.leftIsland.x : root.pill.x) - Theme.px(40)
            width: (root.rightIsland.visible ? root.rightIsland.x + root.rightIsland.width : root.pill.x + root.pill.width) - x + Theme.px(40); height: Theme.px(150)
            Repeater {
                model: 40
                delegate: Rectangle {
                    id: flake
                    required property int index
                    readonly property real seed: (index * 9301 + 49297) % 233280 / 233280
                    width: Theme.px(2.5 + seed * 3.5); height: width; radius: width / 2
                    color: "white"
                    opacity: 0.35 + seed * 0.5
                    x: (snow.width * ((index * 0.6180339) % 1)) + Math.sin(y / Theme.px(14) + index) * Theme.px(5)
                    NumberAnimation on y {
                        running: snow.visible
                        loops: Animation.Infinite
                        from: -Theme.px(10) - flake.seed * snow.height; to: snow.height
                        duration: 4200 + flake.seed * 4800
                    }
                }
            }
        }
        Item {
            id: hat
            visible: root.on
            width: Theme.px(30); height: Theme.px(26)
            readonly property Item host: root.leftIsland.visible ? root.leftIsland : root.pill
            x: host.x + Theme.px(2); y: host.y - height + Theme.px(9)
            rotation: -22
            transformOrigin: Item.BottomRight
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {          // red cone, flopping to the left
                    fillColor: "#d7263d"; strokeColor: "transparent"
                    startX: hat.width * 0.12; startY: hat.height * 0.82
                    PathQuad { x: hat.width * 0.16; y: hat.height * 0.16; controlX: hat.width * 0.02; controlY: hat.height * 0.36 }
                    PathQuad { x: hat.width * 0.95; y: hat.height * 0.82; controlX: hat.width * 0.7; controlY: hat.height * 0.1 }
                    PathLine { x: hat.width * 0.12; y: hat.height * 0.82 }
                }
            }
            Rectangle { x: 0; y: hat.height * 0.72; width: hat.width; height: hat.height * 0.26; radius: height / 2; color: "#f4f1ec" }
            Rectangle { x: hat.width * 0.06; y: hat.height * 0.04; width: Theme.px(8); height: width; radius: width / 2; color: "#f4f1ec" }
        }
}
