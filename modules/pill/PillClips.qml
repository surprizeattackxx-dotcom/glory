import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.components
import qs.services

// Clipboard viewer: everything you copied lately. Text on the left (type to filter, Enter / click copies the
// top / that one, x forgets it), pictures on the right (the images you copied, click puts one back).
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(660)
    implicitHeight: Theme.px(420)
    property var imgs: []
    onActiveChanged: if (active) { input.text = ""; imgP.running = false; imgP.running = true; input.forceActiveFocus() }
    Keys.onEscapePressed: done()

    readonly property var hits: {
        const q = input.text.trim().toLowerCase()
        return Clipboard.history.filter(h => !q || h.value.toLowerCase().includes(q))
    }

    Process {
        id: imgP
        command: ["sh", "-c", "ls -1t \"$HOME/.cache/glory/shots\"/*.png 2>/dev/null | head -8"]
        stdout: StdioCollector { onStreamFinished: root.imgs = text.split("\n").filter(l => l.startsWith("/")) }
    }
    function copyImg(p) { Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < '" + p.replace(/'/g, "'\\''") + "'"]); root.done() }

    Item {
        anchors { fill: parent; margins: Theme.px(20) }

        Rectangle {
            id: bar
            width: parent.width; height: Theme.px(36); radius: Theme.px(10)
            color: Theme.pitchCard
            border.width: 1; border.color: input.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.10)
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: Theme.px(12); rightMargin: Theme.px(70) }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.pillText; selectionColor: Theme.primary; clip: true
                font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                onAccepted: if (root.hits.length) { Clipboard.copy(root.hits[0].value); root.done() }
                Keys.onEscapePressed: root.done()
                Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; text: "search what you copied"; color: Theme.pillDim; font: input.font }
            }
            Text { anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                text: root.hits.length + (root.hits.length === 1 ? " item" : " items"); color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
        }

        ListView {
            id: list
            anchors { left: parent.left; top: bar.bottom; bottom: foot.top; topMargin: Theme.px(12); bottomMargin: Theme.px(8) }
            width: root.imgs.length ? parent.width * 0.58 : parent.width
            clip: true; spacing: Theme.px(6)
            model: root.hits
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: it
                required property var modelData
                required property int index
                width: list.width; height: Math.min(Theme.px(66), Math.max(Theme.px(38), tx.implicitHeight + Theme.px(18))); radius: Theme.px(9)
                color: im.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : (index === 0 ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.10) : Theme.pitchCard)
                Behavior on color { ColorAnimation { duration: 120 } }
                Text { id: tx; anchors { left: parent.left; right: parent.right; leftMargin: Theme.px(12); rightMargin: Theme.px(34); verticalCenter: parent.verticalCenter }
                    text: it.modelData.value.trim().slice(0, 300); color: Theme.pillText; wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideRight
                    font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
                MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Clipboard.copy(it.modelData.value); root.done() } }
                MouseArea { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: Theme.px(30); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    visible: im.containsMouse || containsMouse; onClicked: Clipboard.remove(it.modelData.value)
                    Text { anchors.centerIn: parent; text: "✕"; color: parent.containsMouse ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11) } } }
            }
            Text { anchors.centerIn: parent; visible: root.hits.length === 0
                text: Clipboard.history.length ? "nothing matches" : "nothing copied yet"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true } }
        }

        // pictures
        Flow {
            visible: root.imgs.length > 0
            anchors { right: parent.right; top: bar.bottom; topMargin: Theme.px(12) }
            width: parent.width * 0.38; spacing: Theme.px(8)
            Repeater {
                model: root.imgs
                delegate: Rectangle {
                    id: th
                    required property string modelData
                    width: (parent.width - Theme.px(8)) / 2; height: width * 0.62; radius: Theme.px(8); color: Theme.pitchCard; clip: true
                    Image { anchors.fill: parent; source: "file://" + th.modelData; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 360; smooth: true }
                    Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 1; border.color: tm.containsMouse ? Theme.primary : Qt.rgba(1, 1, 1, 0.1) }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyImg(th.modelData) }
                }
            }
        }

        Row {
            id: foot
            anchors { left: parent.left; bottom: parent.bottom }
            spacing: Theme.px(16)
            Text { text: "enter copies the first  ·  click copies  ·  ✕ forgets"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9.5) } }
        }
        MouseArea { anchors { right: parent.right; bottom: parent.bottom } width: cl.implicitWidth + Theme.px(8); height: Theme.px(18); cursorShape: Qt.PointingHandCursor; hoverEnabled: true
            onClicked: Clipboard.clear()
            Text { id: cl; anchors.centerIn: parent; text: "clear all"; color: parent.containsMouse ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(9.5) } } }
    }
}
