import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services

// The team: six cards with sprite, level, types and progress to the next level, plus the trainer's numbers.
// Click a card to make that Pokemon the leader (the one that walks on your windows).
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-team"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    function close() { Desk.teamOpen = false }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.02, 0.03, 0.07, 0.76)
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: win.close() }
        focus: true
        Keys.onEscapePressed: win.close()
    }

    Column {
        anchors.centerIn: parent
        spacing: Theme.px(22)

        // trainer strip
        Glass {
            width: grid.width; height: Theme.px(92)
            radius: Theme.rCard
            fill: Qt.rgba(Theme.raised.r, Theme.raised.g, Theme.raised.b, 0.86)
            Row {
                anchors.fill: parent; anchors.margins: Theme.px(22)
                spacing: Theme.px(34)
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: Poke.trainer.login || "Trainer"; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.px(24); weight: Font.DemiBold } }
                    Text { text: "GitHub trainer"; color: Theme.textFaint; font { family: Theme.fontMono; pixelSize: Theme.px(11); letterSpacing: Theme.px(3) } }
                }
                Repeater {
                    model: [
                        { k: "CONTRIBUTIONS", v: Poke.trainer.total, hint: "last 12 months" },
                        { k: "STREAK", v: Poke.trainer.streak + (Poke.trainer.streak === 1 ? " day" : " days"), hint: "x" + Poke.trainer.multiplier + " XP" },
                        { k: "TODAY", v: Poke.trainer.today, hint: "" },
                        { k: "SCORE", v: Math.round(Poke.trainer.score), hint: "XP" }
                    ]
                    delegate: Column {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: modelData.v; color: Theme.primary; font { family: Theme.fontDisplay; pixelSize: Theme.px(26); weight: Font.Light } }
                        Text { text: modelData.k + (modelData.hint ? "  ·  " + modelData.hint : ""); color: Theme.textFaint; font { family: Theme.fontMono; pixelSize: Theme.px(10); letterSpacing: Theme.px(2) } }
                    }
                }
            }
        }

        Grid {
            id: grid
            columns: 3
            spacing: Theme.px(18)
            Repeater {
                model: Poke.team
                delegate: Glass {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool leader: index === Poke.leader
                    readonly property color tc: Poke.typeColor[modelData.types[0]] ?? Theme.primary
                    width: Theme.px(380); height: Theme.px(210)
                    radius: Theme.rCard
                    fill: Qt.rgba(Theme.raised.r, Theme.raised.g, Theme.raised.b, 0.86)
                    border.border.color: leader ? tc : Theme.hairline
                    border.border.width: leader ? 2 : 1
                    opacity: 0; scale: 0.94
                    Component.onCompleted: arrive.start()
                    SequentialAnimation { id: arrive
                        PauseAnimation { duration: card.index * 45 }
                        ParallelAnimation {
                            NumberAnimation { target: card; property: "opacity"; to: 1; duration: 220 }
                            SpringAnimation { target: card; property: "scale"; to: 1; spring: Motion.panelSpring.spring; damping: Motion.panelSpring.damping; epsilon: 0.002 }
                        }
                    }
                    // a soft glow of the type colour behind the sprite
                    Rectangle { x: Theme.px(18); y: Theme.px(30); width: Theme.px(150); height: width; radius: width / 2; color: Qt.rgba(card.tc.r, card.tc.g, card.tc.b, 0.16) }
                    AnimatedImage {
                        id: spr
                        x: Theme.px(18) + (Theme.px(150) - width) / 2
                        y: Theme.px(30) + (Theme.px(150) - height) / 2
                        source: card.modelData.gif ? "file://" + card.modelData.gif : (card.modelData.png ? "file://" + card.modelData.png : "")
                        smooth: false
                        playing: true
                        width: implicitWidth * Math.min(3, Theme.px(130) / Math.max(implicitWidth, implicitHeight, 1))
                        height: implicitHeight * (width / Math.max(implicitWidth, 1))
                    }
                    Column {
                        x: Theme.px(190); y: Theme.px(26); width: parent.width - Theme.px(208)
                        spacing: Theme.px(8)
                        Row {
                            spacing: Theme.px(8)
                            Text { text: Poke.cap(card.modelData.name); color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.px(22); weight: Font.DemiBold } }
                            Glyph { visible: card.leader; text: "\uf005"; size: Theme.px(15); color: card.tc; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Text { text: "Lv " + card.modelData.level; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(15) } }
                        Row {
                            spacing: Theme.px(6)
                            Repeater {
                                model: card.modelData.types
                                delegate: Rectangle {
                                    required property string modelData
                                    width: tl.implicitWidth + Theme.px(16); height: Theme.px(22); radius: height / 2
                                    color: Qt.rgba(Qt.color(Poke.typeColor[modelData] ?? "#888").r, Qt.color(Poke.typeColor[modelData] ?? "#888").g, Qt.color(Poke.typeColor[modelData] ?? "#888").b, 0.28)
                                    border.width: 1; border.color: Poke.typeColor[modelData] ?? "#888"
                                    Text { id: tl; anchors.centerIn: parent; text: modelData.toUpperCase(); color: Theme.text; font { family: Theme.fontMono; pixelSize: Theme.px(10); letterSpacing: Theme.px(1) } }
                                }
                            }
                        }
                        Text {
                            text: card.modelData.next ? "evolves into " + Poke.cap(card.modelData.next.name) + " at Lv " + card.modelData.next.level : "final form"
                            color: Theme.textFaint; font { family: Theme.fontText; pixelSize: Theme.px(12) }
                        }
                    }
                    // progress to the next level
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.px(22) }
                        height: Theme.px(8); radius: height / 2; color: Theme.hairline
                        Rectangle { height: parent.height; radius: height / 2; color: card.tc; width: parent.width * card.modelData.progress
                            Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } } }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Poke.leader = card.index }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "click a Pokemon to make it your leader     esc to close"
            color: Theme.textFaint; font { family: Theme.fontMono; pixelSize: Theme.px(12); letterSpacing: Theme.px(2) }
        }
    }
}
