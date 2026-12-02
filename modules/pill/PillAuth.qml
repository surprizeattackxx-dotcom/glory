import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Admin password prompt (polkit). Enter submits, Esc cancels.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(520)
    implicitHeight: Theme.px(262)
    readonly property var f: PolkitAuth.flow
    onActiveChanged: if (active) { pw.text = ""; pw.forceActiveFocus() }
    Keys.onEscapePressed: PolkitAuth.cancel()

    Column {
        anchors { fill: parent; margins: Theme.px(26) }
        spacing: Theme.px(14)
        Row {
            spacing: Theme.px(14)
            Image {
                width: Theme.px(44); height: width; sourceSize: Qt.size(88, 88)
                source: Quickshell.iconPath(root.f?.iconName || "dialog-password", "dialog-password")
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(3)
                Text { text: "Authentication required"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
                Text { text: root.f?.actionId ?? ""; color: Theme.pillDim; elide: Text.ElideRight; width: Theme.px(400); font { family: Theme.fontMono; pixelSize: Theme.px(9.5) } }
            }
        }
        Text {
            width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
            text: root.f?.message ?? ""; color: Qt.rgba(1, 1, 1, 0.8)
            font { family: Theme.fontMono; pixelSize: Theme.px(11.5) }
        }
        Rectangle {
            width: parent.width; height: Theme.px(40); radius: Theme.px(10)
            color: Qt.rgba(1, 1, 1, 0.07)
            border.width: pw.activeFocus ? 2 : 1
            border.color: PolkitAuth.error !== "" ? Theme.error : (pw.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.12))
            TextInput {
                id: pw
                anchors { fill: parent; leftMargin: Theme.px(14); rightMargin: Theme.px(14) }
                verticalAlignment: TextInput.AlignVCenter
                echoMode: (root.f?.responseVisible ?? false) ? TextInput.Normal : TextInput.Password
                passwordCharacter: "•"
                color: Theme.pillText; selectionColor: Theme.primary
                font { family: Theme.fontMono; pixelSize: Theme.px(14) }
                enabled: root.f?.isResponseRequired ?? false
                onAccepted: { const t = text; text = ""; PolkitAuth.submit(t) }
                Text {
                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: pw.text === ""
                    text: (root.f?.inputPrompt ?? "Password").replace(/:\s*$/, ""); color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                }
            }
        }
        Text {
            visible: text !== ""
            text: PolkitAuth.error !== "" ? PolkitAuth.error : (root.f?.supplementaryMessage ?? "")
            color: (PolkitAuth.error !== "" || (root.f?.supplementaryIsError ?? false)) ? Theme.error : Theme.pillDim
            font { family: Theme.fontMono; pixelSize: Theme.px(10.5) }
        }
        Row {
            spacing: Theme.px(10)
            layoutDirection: Qt.RightToLeft
            width: parent.width
            MouseArea {
                width: ok.implicitWidth + Theme.px(34); height: Theme.px(32); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: pw.accepted()
                Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, parent.containsMouse ? 0.4 : 0.26) }
                Text { id: ok; anchors.centerIn: parent; text: "Authenticate"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(11.5); weight: Font.Bold } }
            }
            MouseArea {
                width: cn.implicitWidth + Theme.px(34); height: Theme.px(32); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: PolkitAuth.cancel()
                Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, parent.containsMouse ? 0.14 : 0.07) }
                Text { id: cn; anchors.centerIn: parent; text: "Cancel"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(11.5); weight: Font.Bold } }
            }
        }
    }
}
