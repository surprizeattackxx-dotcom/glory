import QtQuick
import qs.core
import qs.components
import qs.services

// Notes state of the pill: add line, list with check / edit / delete.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(480)
    implicitHeight: Math.min(Theme.px(520), col.implicitHeight + Theme.px(32))
    onActiveChanged: if (active) { input.text = ""; input.forceActiveFocus() }
    Keys.onEscapePressed: done()

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(10)

        Item {
            width: parent.width; height: Theme.px(22)
            Text { text: "Notes"; color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } }
            Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: Notes.items.length - Notes.open > 0 ? "clear done" : Notes.open + " open"
                color: clr.containsMouse ? Theme.primary : Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                MouseArea { id: clr; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    enabled: Notes.items.length - Notes.open > 0; onClicked: Notes.clearDone() }
            }
        }

        Rectangle {
            width: parent.width; height: Theme.px(36); radius: Theme.px(10)
            color: Theme.pitchCard
            border.width: 1; border.color: input.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.10)
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: Theme.px(12); rightMargin: Theme.px(12) }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.pillText; selectionColor: Theme.primary; clip: true
                font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                onAccepted: { Notes.add(text); text = "" }
                Keys.onEscapePressed: root.done()
                Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter
                    text: "write a note, enter saves"; color: Theme.pillDim; font: input.font }
            }
        }

        ListView {
            id: list
            width: parent.width
            height: Math.min(contentHeight, Theme.px(380))
            clip: true
            spacing: Theme.px(2)
            model: Notes.items
            boundsBehavior: Flickable.StopAtBounds
            add: Transition { NumberAnimation { properties: "opacity"; from: 0; to: 1; duration: 200 } }
            delegate: Item {
                id: note
                required property var modelData
                width: list.width; height: Math.max(Theme.px(36), body.implicitHeight + Theme.px(14))
                HoverHandler { id: nh }
                Rectangle { anchors.fill: parent; radius: Theme.px(9); color: nh.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent" }
                MouseArea {
                    id: chk
                    anchors { left: parent.left; leftMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                    width: Theme.px(18); height: width
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notes.toggle(note.modelData.id)
                    Rectangle {
                        anchors.fill: parent; radius: Theme.px(5)
                        color: note.modelData.done ? Theme.primary : "transparent"
                        border.width: Theme.px(1.5); border.color: note.modelData.done ? Theme.primary : Theme.pillDim
                        Glyph { anchors.centerIn: parent; visible: note.modelData.done; text: "\uf00c"; size: Theme.px(9); color: Theme.pitch }
                    }
                }
                TextEdit {
                    id: body
                    anchors { left: chk.right; leftMargin: Theme.px(10); right: del.left; rightMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                    text: note.modelData.text
                    wrapMode: TextEdit.Wrap
                    color: note.modelData.done ? Theme.pillDim : Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(12); strikeout: note.modelData.done }
                    selectByMouse: true
                    selectionColor: Theme.primary
                    onEditingFinished: if (text !== note.modelData.text) Notes.edit(note.modelData.id, text)
                    Keys.onReturnPressed: focus = false
                }
                MouseArea {
                    id: del
                    anchors { right: parent.right; rightMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                    width: Theme.px(20); height: width
                    visible: nh.hovered
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notes.remove(note.modelData.id)
                    Glyph { anchors.centerIn: parent; text: "\uf00d"; size: Theme.px(10); color: Theme.error }
                }
            }
        }
        Text {
            visible: Notes.items.length === 0
            text: "nothing yet. tip: type +something in Spotlight"
            color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true }
        }
    }
}
