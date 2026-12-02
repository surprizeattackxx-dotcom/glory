import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import qs.core
import qs.components
import qs.services

// Equalizer ported from ilyamiro/serpantinum (media/MusicEqView.qml + MusicEqualizerState.qml), same structure and timings:
// ten vertical sliders; picking a preset sends a lightning bolt (eq_lightning shader) across the handles, and each slider
// answers with a track pulse, a blurred ring and a handle pop as the bolt reaches it; presets in a 4-column grid.
// Data is the loaded EasyEffects preset, sampled at the ten slider frequencies.
FocusScope {
    id: root
    property bool active: false
    signal done()
    implicitWidth: Theme.px(560)
    implicitHeight: Theme.px(350)
    onActiveChanged: { Eq.viewing = active; if (active) forceActiveFocus() }
    Keys.onEscapePressed: done()

    function s(v) { return Theme.px(v) }
    readonly property color eqAccentColor: Theme.primary
    readonly property color textC: Theme.pillText
    readonly property color subC: Theme.pillDim
    readonly property var freqs: [31, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    readonly property var lbls: ["31", "63", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]

    // the ten slider values: the preset's response at each frequency
    readonly property var vals: { Eq.bands; return freqs.map(f => Math.max(-12, Math.min(12, Math.round(Eq.totalDb(f))))) }
    property var shown: vals.slice()           // what the sliders/shader show (follows vals, but holds still while dragging)
    onValsChanged: if (!anyPressed) shown = vals.slice()
    property bool anyPressed: false
    function nearestBand(f) {
        let b = -1, d = 1e9
        for (let i = 0; i < Eq.bands.length; i++) { const k = Math.abs(Math.log(Eq.bands[i].f / f)); if (k < d) { d = k; b = i } }
        return b
    }
    function commit(i, v) {
        const j = nearestBand(freqs[i]); if (j < 0) return
        Eq.setBandGain(j, Eq.bands[j].g + (v - vals[i]))
        Eq.applyLive()
    }

    // ---- the lightning (MusicEqualizerState) ----
    property real eqLightningProgress: 0.0
    property real eqLightningFade: 1.0
    SequentialAnimation {
        id: eqLightningAnim
        running: false
        ScriptAction { script: { root.eqLightningFade = 0.0; root.eqLightningProgress = 0.0 } }
        NumberAnimation { target: root; property: "eqLightningProgress"; from: 0.0; to: 10.0; duration: 650; easing.type: Easing.OutSine }
        PauseAnimation { duration: 150 }
        NumberAnimation { target: root; property: "eqLightningFade"; from: 0.0; to: 1.0; duration: 800; easing.type: Easing.OutQuad }
        ScriptAction { script: { root.eqLightningProgress = 0.0 } }
    }
    Connections { target: Eq; function onLoadTickChanged() { if (root.active) eqLightningAnim.restart() } }

    ColumnLayout {
        anchors { fill: parent; margins: root.s(20) }
        spacing: root.s(12)

        RowLayout {
            Layout.fillWidth: true
            Text { text: Eq.running ? (Eq.current === Eq.liveName ? "Custom" : Eq.current) : "EasyEffects is not running"; color: root.textC; elide: Text.ElideRight; Layout.fillWidth: true
                font { family: Theme.fontMono; pixelSize: root.s(12); weight: Font.Bold } }
            MouseArea { Layout.preferredWidth: au.implicitWidth; Layout.preferredHeight: root.s(20); cursorShape: Qt.PointingHandCursor
                onClicked: Config.s.eqAuto = !Config.s.eqAuto
                Text { id: au; anchors.centerIn: parent; text: Config.s.eqAuto ? "Auto" + (Eq.playingName ? " · " + Eq.playingName + (Eq.rules[Eq.playing] ? " → " + Eq.rules[Eq.playing] : "") : "") : "Auto off"
                    color: Config.s.eqAuto ? root.eqAccentColor : root.subC; font { family: Theme.fontMono; pixelSize: root.s(11); weight: Font.Bold } } }
            MouseArea { Layout.preferredWidth: bt.implicitWidth; Layout.preferredHeight: root.s(20); cursorShape: Qt.PointingHandCursor; onClicked: Eq.toggleBypass()
                Text { id: bt; anchors.centerIn: parent; text: Eq.enabled ? "On" : "Bypassed"; color: Eq.enabled ? root.eqAccentColor : root.subC; font { family: Theme.fontMono; pixelSize: root.s(11); weight: Font.Bold } } }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(155)

            Row {
                id: eqSliderRow
                anchors.fill: parent
                z: 1

                Repeater {
                    model: 10
                    delegate: Item {
                        id: sliderDelegate
                        required property int index
                        width: eqSliderRow.width / 10
                        height: eqSliderRow.height

                        property real dist: root.eqLightningProgress - index
                        property real hitPulse: dist >= 0 && dist < 1.0 ? Math.sin(dist * Math.PI) : 0.0
                        property real trackPulse: 0.0
                        property real ringPulse: 0.0
                        property real flashFade: 0.0
                        property bool hasFired: false

                        onDistChanged: {
                            if (dist <= 0.05) hasFired = false
                            else if (dist > 0.4 && !hasFired) {
                                hasFired = true
                                trackPulseAnim.restart(); ringPulseAnim.restart(); flashFadeAnim.restart()
                            }
                        }
                        NumberAnimation { id: trackPulseAnim; target: sliderDelegate; property: "trackPulse"; from: 0.0; to: 1.0; duration: 1000; easing.type: Easing.OutQuart }
                        NumberAnimation { id: ringPulseAnim; target: sliderDelegate; property: "ringPulse"; from: 1.0; to: 0.0; duration: 1500; easing.type: Easing.OutExpo }
                        NumberAnimation { id: flashFadeAnim; target: sliderDelegate; property: "flashFade"; from: 1.0; to: 0.0; duration: 1500; easing.type: Easing.OutSine }

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: root.s(4)
                            Slider {
                                id: eqSlider
                                Layout.fillHeight: true
                                Layout.alignment: Qt.AlignHCenter
                                orientation: Qt.Vertical
                                from: -12; to: 12
                                stepSize: 1
                                hoverEnabled: true
                                value: root.shown[sliderDelegate.index] ?? 0
                                onPressedChanged: {
                                    root.anyPressed = eqSlider.pressed
                                    if (!pressed) root.commit(sliderDelegate.index, Math.round(value))
                                }
                                Behavior on value { enabled: !eqSlider.pressed; NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }

                                background: Rectangle {
                                    id: trackBg
                                    x: eqSlider.leftPadding + (eqSlider.availableWidth - width) / 2
                                    y: eqSlider.topPadding
                                    implicitWidth: root.s(12)
                                    implicitHeight: root.s(130)
                                    width: root.s(12); height: eqSlider.availableHeight
                                    radius: root.s(6)
                                    color: Qt.rgba(1, 1, 1, 0.09)

                                    layer.enabled: true
                                    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.9; shadowBlur: 0.5; shadowVerticalOffset: 1 }

                                    Rectangle {
                                        z: -1
                                        anchors.centerIn: parent
                                        width: parent.width + root.s(17) + sliderDelegate.ringPulse * root.s(34)
                                        height: parent.height + root.s(17) + sliderDelegate.ringPulse * root.s(51)
                                        radius: parent.radius + root.s(8) + sliderDelegate.ringPulse * root.s(17)
                                        color: "transparent"
                                        border.color: root.eqAccentColor
                                        border.width: root.s(2) + sliderDelegate.ringPulse * root.s(4)
                                        opacity: sliderDelegate.ringPulse * 0.8 * (1.0 - root.eqLightningFade)
                                        layer.enabled: true
                                        layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 1.0 }
                                    }

                                    Item {
                                        width: parent.width
                                        height: (1 - eqSlider.visualPosition) * parent.height
                                        y: eqSlider.visualPosition * parent.height
                                        layer.enabled: true
                                        layer.effect: MultiEffect { maskEnabled: true; maskSource: eqFillMask }

                                        Rectangle { id: eqFillMask; anchors.fill: parent; radius: root.s(6); visible: false; layer.enabled: true }

                                        Rectangle {
                                            anchors.fill: parent
                                            color: root.eqAccentColor

                                            Rectangle {
                                                anchors.fill: parent
                                                opacity: sliderDelegate.flashFade
                                                gradient: Gradient {
                                                    orientation: Gradient.Vertical
                                                    GradientStop { position: 0.0; color: Qt.lighter(root.eqAccentColor, 1.3) }
                                                    GradientStop { position: 0.5; color: root.eqAccentColor }
                                                    GradientStop { position: 1.0; color: "transparent" }
                                                }
                                            }
                                            Rectangle {
                                                width: parent.width
                                                height: root.s(70)
                                                y: (sliderDelegate.trackPulse * (parent.height + height)) - height
                                                opacity: Math.sin(sliderDelegate.trackPulse * Math.PI) * 2.0 * (1.0 - root.eqLightningFade)
                                                gradient: Gradient {
                                                    orientation: Gradient.Vertical
                                                    GradientStop { position: 0.0; color: "transparent" }
                                                    GradientStop { position: 0.2; color: root.eqAccentColor }
                                                    GradientStop { position: 0.5; color: root.textC }
                                                    GradientStop { position: 0.8; color: Qt.lighter(root.eqAccentColor, 1.2) }
                                                    GradientStop { position: 1.0; color: "transparent" }
                                                }
                                                layer.enabled: true
                                                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: root.eqAccentColor; shadowBlur: 1.0; shadowOpacity: 1.0 }
                                            }
                                        }
                                    }
                                }

                                handle: Rectangle {
                                    id: eqHandle
                                    x: eqSlider.leftPadding + (eqSlider.availableWidth - width) / 2
                                    y: eqSlider.topPadding + eqSlider.visualPosition * (eqSlider.availableHeight - height)
                                    implicitWidth: root.s(16); implicitHeight: root.s(16)
                                    width: root.s(16); height: root.s(16)
                                    radius: root.s(8)
                                    property color handleColor: root.textC
                                    property color handleHoverColor: Qt.lighter(root.eqAccentColor, 1.15)
                                    property color handleDragColor: Qt.lighter(root.eqAccentColor, 1.30)
                                    color: eqSlider.pressed ? handleDragColor : (eqSlider.hovered ? handleHoverColor : handleColor)
                                    Behavior on color { ColorAnimation { duration: 150 } }

                                    property real targetScale: eqSlider.pressed ? 1.25 : (eqSlider.hovered ? 1.08 : 1.0)
                                    Behavior on targetScale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                    property real popScale: 1.0
                                    property real flashOpacity: 0.0
                                    SequentialAnimation {
                                        id: eqHandlePopAnim
                                        NumberAnimation { target: eqHandle; property: "popScale"; to: 1.12; duration: 100; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: eqHandle; property: "popScale"; to: 1.0; duration: 250; easing.type: Easing.OutCubic }
                                    }
                                    Connections {
                                        target: eqSlider
                                        function onMoved() { eqHandlePopAnim.restart() }
                                        function onPressedChanged() { if (!eqSlider.pressed) { eqHandle.flashOpacity = 0.35; eqHandleFlashAnim.restart() } }
                                    }
                                    property var catColors: [root.eqAccentColor, Theme.secondary, Qt.lighter(root.eqAccentColor, 1.25), root.eqAccentColor, Theme.secondary]

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: parent.width + root.s(31) * sliderDelegate.hitPulse
                                        height: width
                                        radius: width / 2
                                        color: parent.catColors[sliderDelegate.index % parent.catColors.length]
                                        opacity: sliderDelegate.hitPulse * (1.0 - root.eqLightningFade)
                                        layer.enabled: true
                                        layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 1.0 }
                                    }
                                    Rectangle {
                                        anchors.fill: parent; radius: parent.radius; color: "#ffffff"; opacity: eqHandle.flashOpacity
                                        PropertyAnimation on opacity { id: eqHandleFlashAnim; to: 0; duration: 250; easing.type: Easing.OutCubic }
                                    }
                                    scale: (targetScale * popScale) + (sliderDelegate.hitPulse * 0.4 * (1.0 - root.eqLightningFade))
                                }
                            }
                            Text {
                                text: root.lbls[sliderDelegate.index]
                                color: root.subC
                                font { family: Theme.fontMono; pixelSize: root.s(9.5); weight: Font.Bold }
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                }
            }

            ShaderEffect {
                id: lightningCanvas
                anchors.fill: parent
                opacity: 1.0 - root.eqLightningFade
                z: 0
                property real animTime: 0.0
                NumberAnimation on animTime { running: root.active; loops: Animation.Infinite; from: 0; to: 1000; duration: 1000000 }
                property vector2d itemSize: Qt.vector2d(width, height)
                property real time: animTime
                property real progress: root.eqLightningProgress
                property real fade: root.eqLightningFade
                property real scale: root.s(1.0)
                property color accentColor: root.eqAccentColor
                property vector4d bands0: Qt.vector4d(root.shown[0] ?? 0, root.shown[1] ?? 0, root.shown[2] ?? 0, root.shown[3] ?? 0)
                property vector4d bands1: Qt.vector4d(root.shown[4] ?? 0, root.shown[5] ?? 0, root.shown[6] ?? 0, root.shown[7] ?? 0)
                property vector4d bands2: Qt.vector4d(root.shown[8] ?? 0, root.shown[9] ?? 0, root.s(10), root.s(30))
                fragmentShader: Qt.resolvedUrl("../../shaders/eq_lightning.v1.frag.qsb")
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 4; rowSpacing: root.s(7); columnSpacing: root.s(8)
            Repeater {
                model: Eq.presets.filter(p => p !== Eq.liveName)
                delegate: Rectangle {
                    id: chip
                    required property string modelData
                    readonly property bool isActivePreset: Eq.current === modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: root.s(28)
                    radius: root.s(8)
                    color: isActivePreset ? root.eqAccentColor : (cm.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07))
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Text { anchors { fill: parent; leftMargin: root.s(6); rightMargin: root.s(6) } horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: chip.modelData; elide: Text.ElideRight
                        color: chip.isActivePreset ? "#14141f" : root.subC
                        font { family: Theme.fontMono; pixelSize: root.s(10); weight: Font.Medium } }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Eq.pick(chip.modelData) }
                }
            }
        }
    }
}
