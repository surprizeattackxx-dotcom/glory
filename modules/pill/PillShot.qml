import QtQuick
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Screenshot island: thumbnail + Save / Annotate / Open. Hover keeps it up; the x dismisses.
MouseArea {
    id: root
    readonly property var s: Shots.current ?? last
    property var last: ({ path: "", t: 0 })
    onSChanged: if (Shots.current) last = Shots.current
    implicitWidth: Theme.px(630)
    implicitHeight: Theme.px(104)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    HoverHandler { onHoveredChanged: Shots.hold = hovered }
    onClicked: m => { if (m.button === Qt.RightButton) Shots.dismiss() }

    ClippingRectangle {
        id: thumb
        anchors { left: parent.left; leftMargin: Theme.px(24); verticalCenter: parent.verticalCenter }
        width: Theme.px(150); height: Theme.px(84); radius: Theme.px(10); color: Theme.wash(0.06)
        border.width: 1; border.color: Theme.wash(0.14)
        Image { anchors.fill: parent; source: root.s.path ? "file://" + root.s.path : ""; sourceSize: Qt.size(320, 180); fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Shots.open() }
    }
    Column {
        anchors { left: thumb.right; leftMargin: Theme.px(16); right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(10)
        Row {
            spacing: Theme.px(8)
            Glyph { text: "\uf030"; size: Theme.px(12); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "Screenshot"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } anchors.verticalCenter: parent.verticalCenter }
            Text { text: "copied to clipboard"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10) } anchors.verticalCenter: parent.verticalCenter }
        }
        Row {
            spacing: Theme.px(8)
            Repeater {
                model: [
                    { t: "Save", g: "\uf0c7", f: 0 },
                    { t: "Annotate", g: "\uf040", f: 1 },
                    { t: "Text", g: "\uf15c", f: 3 },
                    { t: "Search", g: "\uf002", f: 4 },
                    { t: "Translate", g: "\uf1ab", f: 5 },
                    { t: "Open", g: "\uf08e", f: 2 }
                ]
                delegate: MouseArea {
                    id: b
                    required property var modelData
                    width: bl.implicitWidth + Theme.px(18); height: Theme.px(28)
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: modelData.f === 0 ? Shots.save()
                             : modelData.f === 1 ? Shots.annotate()
                             : modelData.f === 3 ? Shots.ocrCurrent()
                             : modelData.f === 4 ? Shots.lensCurrent()
                             : modelData.f === 5 ? Shots.translateCurrent()
                             : Shots.open()
                    Rectangle { anchors.fill: parent; radius: height / 2
                        color: b.modelData.f === 0 ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, b.containsMouse ? 0.36 : 0.22) : Theme.wash(b.containsMouse ? 0.14 : 0.07)
                        Behavior on color { ColorAnimation { duration: 120 } } }
                    Row { id: bl; anchors.centerIn: parent; spacing: Theme.px(6)
                        Glyph { text: b.modelData.g; size: Theme.px(10); color: b.modelData.f === 0 ? Theme.primary : Theme.pillText; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: b.modelData.t; color: b.modelData.f === 0 ? Theme.primary : Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: Font.Bold } anchors.verticalCenter: parent.verticalCenter } }
                }
            }
        }
    }
    MouseArea {
        anchors { right: parent.right; top: parent.top; margins: Theme.px(8) }
        width: Theme.px(22); height: width; cursorShape: Qt.PointingHandCursor
        onClicked: Shots.dismiss()
        Glyph { anchors.centerIn: parent; text: "\uf00d"; size: Theme.px(10); color: Theme.pillDim }
    }
}
