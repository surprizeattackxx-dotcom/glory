import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Alt-Tab: a row of window cards, most recently used first. Selection follows Tab / arrows; Alt release or Enter switches.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Math.min(Theme.px(1100), Math.max(Theme.px(420), Switcher.wins.length * Theme.px(176) + Theme.px(40)))
    implicitHeight: Theme.px(196)
    onActiveChanged: if (active) forceActiveFocus()

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Tab) Switcher.step(1)
        else if (e.key === Qt.Key_Backtab) Switcher.step(-1)
        else if (e.key === Qt.Key_Right) Switcher.step(1)
        else if (e.key === Qt.Key_Left) Switcher.step(-1)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Switcher.commit()
        else if (e.key === Qt.Key_Escape) Switcher.cancel()
        else return
        e.accepted = true
    }
    Keys.onReleased: e => { if (e.key === Qt.Key_Alt && !e.isAutoRepeat) { Switcher.commit(); e.accepted = true } }

    ListView {
        id: list
        anchors { fill: parent; margins: Theme.px(16) }
        orientation: ListView.Horizontal
        spacing: Theme.px(10)
        model: Switcher.wins
        clip: true
        currentIndex: Switcher.sel
        highlightMoveDuration: 140
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: MouseArea {
            id: card
            required property var modelData
            required property int index
            readonly property bool cur: index === Switcher.sel
            readonly property var entry: DesktopEntries.heuristicLookup(modelData.cls)
            width: Theme.px(166); height: list.height
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { Switcher.sel = index; Switcher.commit() }

            Rectangle {
                anchors.fill: parent; radius: Theme.px(14)
                color: card.cur ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Qt.rgba(1, 1, 1, card.containsMouse ? 0.10 : 0.05)
                border.width: card.cur ? 2 : 1
                border.color: card.cur ? Theme.primary : Qt.rgba(1, 1, 1, 0.08)
                scale: card.cur ? 1.0 : 0.96
                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - Theme.px(20)
                spacing: Theme.px(10)
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Theme.px(56); height: width
                    sourceSize: Qt.size(width * 2, height * 2)
                    source: Quickshell.iconPath(card.entry?.icon ?? card.modelData.cls.toLowerCase(), "application-x-executable")
                }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: card.entry?.name ?? card.modelData.cls
                    color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(11.5); weight: Font.Bold }
                }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap
                    text: card.modelData.title; color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                }
            }
            Text {                                      // workspace badge
                anchors { right: parent.right; top: parent.top; margins: Theme.px(9) }
                text: card.modelData.ws; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Bold }
            }
        }
    }
}
