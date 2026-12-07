import QtQuick
import qs.core

Rectangle {
    id: fld
    property alias text: inp.text
    property alias echoMode: inp.echoMode          // TextInput.Password for secrets
    property string placeholder: ""
    signal accepted()
    signal escaped()

    width: Theme.px(220); height: Theme.px(30); radius: Theme.px(8)
    color: Theme.pitchCard
    border.width: 1; border.color: inp.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.10)

    TextInput {
        id: inp
        anchors { fill: parent; leftMargin: Theme.px(10); rightMargin: Theme.px(10) }
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.pillText; selectionColor: Theme.primary; clip: true
        font { family: Theme.fontMono; pixelSize: Theme.px(12) }
        onAccepted: fld.accepted()
        Keys.onEscapePressed: fld.escaped()
        Text {
            visible: !inp.text && !inp.activeFocus; anchors.verticalCenter: parent.verticalCenter
            text: fld.placeholder; color: Theme.pillDim; font: inp.font
        }
    }
}
