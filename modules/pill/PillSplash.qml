import QtQuick
import qs.core
import qs.components
import qs.services

// Splash: something connected / changed. Icon pops in, optional battery bar. Click to run action or dismiss.
MouseArea {
    id: root
    readonly property var d: Island.splashData
    readonly property color tint: d.tone === "dim" ? Theme.pillDim : Theme.primary
    implicitWidth: Math.max(Theme.px(300), row.implicitWidth + Theme.px(40))
    implicitHeight: Theme.px(50)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: m => { if (m.button === Qt.RightButton) Island.dismissSplash(); else Island.invokeSplash() }

    Row {
        id: row
        anchors { left: parent.left; leftMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(12)
        Rectangle {
            id: badge
            width: Theme.px(32); height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.18)
            Glyph { anchors.centerIn: parent; text: root.d.glyph; size: Theme.px(14); color: root.tint }
            // pop in every time a new splash arrives
            scale: 1
            Connections { target: Island; function onSplashDataChanged() { pop.restart() } }
            SequentialAnimation {
                id: pop
                NumberAnimation { target: badge; property: "scale"; from: 0.3; to: 1.15; duration: 220; easing.type: Easing.OutBack }
                NumberAnimation { target: badge; property: "scale"; to: 1; duration: 140 }
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(2)
            Text { text: root.d.title; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
            Row {
                spacing: Theme.px(8)
                Text { text: root.d.sub; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                Rectangle {
                    visible: root.d.value >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.px(60); height: Theme.px(5); radius: height / 2; color: Theme.wash(0.12)
                    Rectangle { height: parent.height; radius: height / 2; width: parent.width * Math.max(0, root.d.value)
                        color: root.d.value < 0.2 ? Theme.error : root.d.value < 0.4 ? Theme.warn : Theme.primary }
                }
            }
        }
    }
}
