import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import qs.core
import qs.components
import qs.services

// Equalizer in the ActivSpot style: a bank of vertical Sliders (dark track, light-blue fill, white handle), a jagged glowing
// line of the live audio running through them with a bloom on the loudest point, 4-column preset chips.
// Bands are the loaded EasyEffects preset's; releasing a slider writes an edited copy ("GLORY Live") and reloads it.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(640)
    implicitHeight: Theme.px(430)
    onActiveChanged: { Eq.viewing = active; if (active) forceActiveFocus() }
    Keys.onEscapePressed: done()

    readonly property color accent: "#89d0f5"
    readonly property color text: Theme.pillText
    readonly property color sub: Theme.pillDim
    readonly property int n: Eq.bands.length
    function fmtF(f) { return f >= 1000 ? (f / 1000).toFixed(f % 1000 ? 1 : 0) + "k" : Math.round(f) + "" }

    ColumnLayout {
        anchors { fill: parent; margins: Theme.px(20) }
        spacing: Theme.px(10)

        // header: title, "Saved" badge, preset name
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Equalizer"; color: root.accent; Layout.fillWidth: true; font { family: Theme.fontMono; pixelSize: Theme.px(14); weight: Font.Bold } }
            Rectangle {
                Layout.preferredHeight: Theme.px(26); Layout.preferredWidth: sv.implicitWidth + Theme.px(24); radius: Theme.px(8)
                color: Eq.enabled ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04)
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Eq.toggleBypass() }
                Text { id: sv; anchors.centerIn: parent; text: !Eq.running ? "Offline" : Eq.enabled ? "On" : "Bypassed"; color: root.text; font { family: Theme.fontMono; pixelSize: Theme.px(11) } }
            }
            Text { text: Eq.current === Eq.liveName ? "Custom" : Eq.current; color: root.sub; elide: Text.ElideRight; Layout.maximumWidth: Theme.px(240)
                font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: Font.Medium } }
        }

        // the sliders
        Item {
            id: bank
            Layout.fillWidth: true; Layout.fillHeight: true

            RowLayout {
                id: sliders
                anchors.fill: parent
                spacing: Theme.px(8)
                Repeater {
                    model: Eq.bands
                    delegate: ColumnLayout {
                        id: col
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true; Layout.fillHeight: true
                        spacing: Theme.px(3)
                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            Slider {
                                id: eqSlider
                                anchors.fill: parent; orientation: Qt.Vertical
                                from: -12; to: 12; stepSize: 0.5
                                value: col.modelData.g
                                onMoved: Eq.setBandGain(col.index, value)
                                onPressedChanged: if (!pressed) Eq.applyLive()
                                Behavior on value { enabled: !eqSlider.pressed; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

                                background: Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Theme.px(8); height: parent.height; radius: width / 2
                                    color: Qt.rgba(0, 0, 0, 0.4)
                                    Rectangle {          // fill from the bottom up to the handle
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                        height: (1 - eqSlider.visualPosition) * parent.height; radius: width / 2
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: root.accent }
                                            GradientStop { position: 0.6; color: Qt.lighter(root.accent, 1.5) }
                                            GradientStop { position: 1.0; color: root.accent }
                                        }
                                        opacity: Eq.enabled ? 1 : 0.4
                                    }
                                }
                                handle: Rectangle {
                                    x: (eqSlider.width - width) / 2
                                    y: eqSlider.visualPosition * (eqSlider.height - height)
                                    width: Theme.px(16); height: width; radius: width / 2; color: "#e9eef2"
                                    scale: eqSlider.pressed ? 1.15 : 1
                                    Behavior on scale { NumberAnimation { duration: 100 } }
                                }
                            }
                        }
                        Text { Layout.alignment: Qt.AlignHCenter; text: root.fmtF(col.modelData.f); color: root.text
                            font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Medium } }
                    }
                }
            }

            // live audio line running over the sliders, with a soft double glow and a bloom on the loudest point
            readonly property var pts: {
                const p = [], s = Eq.spec, m = s.length, h = bank.height
                for (let i = 0; i < m; i++) p.push(Qt.point(bank.width * i / (m - 1), h * 0.5 - (s[i] - 0.25) * h * 0.55))
                return p
            }
            readonly property int peak: { let b = 0; const s = Eq.spec; for (let i = 1; i < s.length; i++) if (s[i] > s[b]) b = i; return b }
            Shape {
                anchors.fill: parent; opacity: Eq.enabled ? 1 : 0.35; enabled: false
                ShapePath { strokeColor: Qt.rgba(0.54, 0.82, 0.96, 0.14); strokeWidth: Theme.px(22); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: bank.pts } }
                ShapePath { strokeColor: Qt.rgba(0.54, 0.82, 0.96, 0.30); strokeWidth: Theme.px(9); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: bank.pts } }
                ShapePath { strokeColor: Qt.rgba(0.54, 0.82, 0.96, 0.85); strokeWidth: Theme.px(2); fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: bank.pts } }
            }
            Rectangle {
                readonly property point pp: bank.pts[bank.peak] ?? Qt.point(0, 0)
                x: pp.x - width / 2; y: pp.y - height / 2; width: Theme.px(46); height: width; radius: width / 2
                color: root.accent; opacity: Eq.enabled ? 0.5 : 0; enabled: false
                Behavior on x { NumberAnimation { duration: 120 } }
                Behavior on y { NumberAnimation { duration: 80 } }
            }
            // sweep on preset change
            Rectangle {
                id: beam
                property real p: -1
                visible: p >= 0; x: bank.width * p - width / 2; width: Theme.px(60); height: parent.height; enabled: false
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(0.54, 0.82, 0.96, 0.25) }
                    GradientStop { position: 1; color: "transparent" } }
                NumberAnimation on p { id: beamA; running: false; from: 0; to: 1.08; duration: 650; easing.type: Easing.InOutQuad; onFinished: beam.p = -1 }
            }
            Connections { target: Eq; function onLoadTickChanged() { beamA.restart() } }

            Text { anchors.centerIn: parent; visible: root.n === 0
                text: !Eq.running ? "start EasyEffects first" : "this preset has no equalizer bands"; color: root.sub
                font { family: Theme.fontMono; pixelSize: Theme.px(11); italic: true } }
        }

        // preset chips, four across
        GridLayout {
            Layout.fillWidth: true
            columns: 4; rowSpacing: Theme.px(6); columnSpacing: Theme.px(6)
            Repeater {
                model: Eq.presets.filter(p => p !== Eq.liveName).slice(0, 12)
                delegate: Rectangle {
                    id: chip
                    required property string modelData
                    readonly property bool isActive: Eq.current === modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: Theme.px(28); radius: Theme.px(8)
                    color: isActive ? root.accent : (cm.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.32))
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Text { anchors { fill: parent; leftMargin: Theme.px(8); rightMargin: Theme.px(8) } horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: chip.modelData; elide: Text.ElideRight; color: chip.isActive ? "#14141f" : root.text
                        font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Medium } }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Eq.load(chip.modelData) }
                }
            }
        }
    }
}
