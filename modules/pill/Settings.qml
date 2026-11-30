import QtQuick
import qs.core
import qs.components
import "settings"

// Settings state of the pill: tab rail on the left, live controls on the right.
// Everything saves instantly to ~/.config/glory/settings.json (core/Config.qml).
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(780)
    implicitHeight: Theme.px(520)
    onActiveChanged: if (active) forceActiveFocus()
    Keys.onEscapePressed: done()
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Tab || e.key === Qt.Key_Down && (e.modifiers & Qt.ControlModifier)) { Desk.settingsTab = (Desk.settingsTab + 1) % tabs.length; e.accepted = true }
        else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Up && (e.modifiers & Qt.ControlModifier)) { Desk.settingsTab = (Desk.settingsTab + tabs.length - 1) % tabs.length; e.accepted = true }
    }

    readonly property var tabs: [
        { name: "Look", glyph: "\uf1fc" },
        { name: "Pill", glyph: "\uf2d0" },
        { name: "Modules", glyph: "\uf009" },
        { name: "Weather", glyph: "\ue30d" },
        { name: "Spotlight", glyph: "\uf002" },
        { name: "Activities", glyph: "\uf253" },
        { name: "Wallpaper", glyph: "\uf03e" },
        { name: "About", glyph: "\uf05a" }
    ]
    Connections { target: Desk; function onSettingsTabChanged() { page.contentY = 0 } }

    // ---- layout -----------------------------------------------------------
    Rectangle {
        id: rail
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Theme.px(10) }
        width: Theme.px(170)
        radius: Theme.px(14)
        color: Theme.pitchCard

        Column {
            anchors { fill: parent; margins: Theme.px(10) }
            spacing: Theme.px(2)
            Item {
                width: parent.width; height: Theme.px(44)
                Text { anchors { left: parent.left; leftMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                    text: "Settings"; color: Theme.pillText
                    font { family: Theme.fontMono; pixelSize: Theme.px(15); weight: Font.Bold } }
            }
            Repeater {
                model: root.tabs
                delegate: MouseArea {
                    id: tb
                    required property var modelData
                    required property int index
                    readonly property bool on: Desk.settingsTab === index
                    width: parent.width; height: Theme.px(34)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Desk.settingsTab = index
                    Rectangle {
                        anchors.fill: parent; radius: Theme.px(9)
                        color: tb.on ? Qt.rgba(1, 1, 1, 0.10) : tb.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    Rectangle {   // active marker
                        visible: tb.on
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: Theme.px(3); height: parent.height * 0.5; radius: 2; color: Theme.primary
                    }
                    Row {
                        anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(10)
                        Glyph { text: tb.modelData.glyph; size: Theme.px(12); width: Theme.px(16); color: tb.on ? Theme.primary : Theme.pillDim
                            anchors.verticalCenter: parent.verticalCenter }
                        Text { text: tb.modelData.name; color: tb.on ? Theme.pillText : Theme.pillDim
                            anchors.verticalCenter: parent.verticalCenter
                            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: tb.on ? Font.Bold : Font.Normal } }
                    }
                }
            }
        }
        Text {
            anchors { left: parent.left; bottom: parent.bottom; margins: Theme.px(16) }
            text: "saved as you go\nesc closes"
            color: Theme.pillDim; lineHeight: 1.2
            font { family: Theme.fontMono; pixelSize: Theme.px(9) }
        }
    }

    Flickable {
        id: page
        anchors { left: rail.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: Theme.px(10); leftMargin: Theme.px(14) }
        contentHeight: body.implicitHeight + Theme.px(10)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Behavior on contentY { NumberAnimation { duration: 120 } }

        Column {
            id: body
            width: page.width - Theme.px(6)
            spacing: Theme.px(2)

            Text {
                text: root.tabs[Desk.settingsTab].name
                color: Theme.pillText
                topPadding: Theme.px(6); bottomPadding: Theme.px(4)
                font { family: Theme.fontMono; pixelSize: Theme.px(18); weight: Font.Bold }
            }

            LookTab       { visible: Desk.settingsTab === 0 }
            PillTab       { visible: Desk.settingsTab === 1 }
            ModulesTab    { visible: Desk.settingsTab === 2 }
            WeatherTab    { visible: Desk.settingsTab === 3; onEscaped: root.done() }
            SpotlightTab  { visible: Desk.settingsTab === 4; onEscaped: root.done() }
            ActivitiesTab { visible: Desk.settingsTab === 5 }
            WallpaperTab  { visible: Desk.settingsTab === 6; onOpenPicker: { root.done(); Desk.pickerOpen = true } }
            AboutTab      { visible: Desk.settingsTab === 7; active: root.active && Desk.settingsTab === 7 }
        }
    }
}
