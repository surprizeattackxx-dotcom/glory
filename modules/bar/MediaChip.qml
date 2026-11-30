import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Now playing, in the dock: album disc + "title · artist" + play/pause. Click the text to open the player card.
Item {
    id: root
    signal openCard()
    property bool cardOpen: false
    visible: Media.active
    implicitWidth: visible ? row.implicitWidth : 0
    implicitHeight: Theme.px(34)

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.px(10)

        // album art
        ClippingRectangle {
            width: Theme.px(30); height: Theme.px(30); radius: width / 2
            color: Theme.card
            anchors.verticalCenter: parent.verticalCenter
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(96, 96) }
            Glyph { anchors.centerIn: parent; text: "\uf001"; size: Theme.px(13); visible: Media.art === ""; color: Theme.textFaint }
            // progress ring around the disc is overkill; a thin playing tint instead
            Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 2; border.color: Media.playing ? Theme.primary : Theme.hairline
                Behavior on border.color { ColorAnimation { duration: Motion.colour } } }
        }

        // text (click = open card)
        TextMetrics { id: m1; text: Media.title;  font { family: Theme.fontDisplay; pixelSize: Theme.px(13); weight: Font.DemiBold } }
        TextMetrics { id: m2; text: Media.artist; font { family: Theme.fontText; pixelSize: Theme.px(11) } }
        MouseArea {
            id: textArea
            width: Math.min(Theme.px(210), Math.max(m1.width, m2.width) + 2)
            height: Theme.px(34)
            anchors.verticalCenter: parent.verticalCenter
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: root.openCard()
            Column {
                id: label
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: Media.title
                    color: textArea.containsMouse || root.cardOpen ? Theme.primary : Theme.text
                    font { family: Theme.fontDisplay; pixelSize: Theme.px(13); weight: Font.DemiBold }
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: Media.artist
                    color: Theme.textDim
                    font { family: Theme.fontText; pixelSize: Theme.px(11) }
                }
            }
        }

        // play / pause
        Hoverable {
            width: Theme.px(30); height: Theme.px(30)
            anchors.verticalCenter: parent.verticalCenter
            hoverScale: 1.2
            onClicked: Media.toggle()
            Glyph { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; size: Theme.px(15); color: Theme.primary }
        }
    }
}
