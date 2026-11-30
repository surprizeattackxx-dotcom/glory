import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// "Ask" state of the pill: a small chat with Claude. Spotlight "@ question" opens it.
// Enter sends a follow-up (same Claude session), Ctrl+N starts over, Ctrl+C copies the last answer.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(620)
    implicitHeight: Math.min(Theme.px(540), col.implicitHeight + Theme.px(32))
    onActiveChanged: if (active) { input.text = ""; input.forceActiveFocus() }
    Keys.onEscapePressed: done()

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(16) }
        spacing: Theme.px(10)

        Item {
            width: parent.width; height: Theme.px(22)
            Row {
                spacing: Theme.px(8); anchors.verticalCenter: parent.verticalCenter
                // a breathing dot while Claude is working
                Rectangle {
                    width: Theme.px(8); height: width; radius: width / 2; anchors.verticalCenter: parent.verticalCenter
                    color: Ask.busy ? Theme.primary : Theme.pillDim
                    SequentialAnimation on opacity { running: Ask.busy; loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                }
                Text { text: "Ask"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } }
                Text { text: "claude " + (Config.s.askModel || "sonnet"); color: Theme.pillDim; anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.px(14)
                Repeater {
                    model: [{ t: "copy", f: () => Quickshell.clipboardText = (Ask.last?.a ?? ""), on: !!Ask.last?.a },
                            { t: Ask.busy ? "stop" : "new", f: () => Ask.busy ? Ask.stop() : Ask.reset(), on: Ask.turns.length > 0 }]
                    delegate: Text {
                        required property var modelData
                        visible: modelData.on
                        text: modelData.t
                        color: ma.containsMouse ? Theme.primary : Theme.pillDim
                        font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.modelData.f() }
                    }
                }
            }
        }

        // the conversation
        Flickable {
            id: flick
            width: parent.width
            height: Math.min(contentHeight, Theme.px(380))
            visible: Ask.turns.length > 0
            contentHeight: convo.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // stick to the bottom while the answer streams in
            onContentHeightChanged: if (contentHeight > height) contentY = contentHeight - height
            Column {
                id: convo
                width: flick.width
                spacing: Theme.px(12)
                Repeater {
                    model: Ask.turns
                    delegate: Column {
                        required property var modelData
                        required property int index
                        width: convo.width
                        spacing: Theme.px(6)
                        // the question, right-aligned bubble
                        Item {
                            width: parent.width; height: qb.height
                            Rectangle {
                                id: qb
                                anchors.right: parent.right
                                width: Math.min(parent.width * 0.8, qt.implicitWidth + Theme.px(24))
                                height: qt.implicitHeight + Theme.px(14)
                                radius: Theme.px(12)
                                color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
                                Text { id: qt; anchors.centerIn: parent; width: parent.width - Theme.px(24)
                                    text: modelData.q; wrapMode: Text.Wrap; color: Theme.pillText
                                    font { family: Theme.fontMono; pixelSize: Theme.px(12) } }
                            }
                        }
                        // the answer
                        Text {
                            width: parent.width
                            text: modelData.error ? "couldn't answer: " + modelData.error
                                : modelData.a ? modelData.a + (modelData.done ? "" : " ▍")
                                : modelData.searching ? "searching the web…" : "thinking…"
                            color: modelData.error ? Theme.error : modelData.a ? Theme.pillText : Theme.pillDim
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            lineHeight: 1.25
                            font { family: Theme.fontMono; pixelSize: Theme.px(13); italic: !modelData.a && !modelData.error }
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width; height: Theme.px(38); radius: Theme.px(12)
            color: Theme.pitchCard
            border.width: 1; border.color: input.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.10)
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: Theme.px(14); rightMargin: Theme.px(14) }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.pillText; selectionColor: Theme.primary; clip: true
                font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                onAccepted: { if (text.trim()) { Ask.ask(text); text = "" } }
                Keys.onEscapePressed: root.done()
                Keys.onPressed: e => {
                    if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_N) { Ask.reset(); e.accepted = true }
                    else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_C && !input.selectedText) { Quickshell.clipboardText = Ask.last?.a ?? ""; e.accepted = true }
                }
                Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter
                    text: Ask.turns.length ? "follow up…   ctrl+n new chat" : "ask anything"; color: Theme.pillDim; font: input.font }
            }
        }
    }
}
