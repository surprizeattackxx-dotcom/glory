import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import qs.core
import qs.components
import qs.services

// Output picker + per-app volumes for the Control Center.
// Idea: Panacea AudioView (MIT) / lunanoir21 island mixer; built on Quickshell Pipewire.
Column {
    id: root
    spacing: Theme.px(8)
    property bool pickOpen: false
    property bool glass: false                 // liquid Control Center: frosted rows
    property var hostScreen: null
    property real hostWinY: 0
    property real tick: 0

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio && n.name !== "glory_eq")
    readonly property var apps: Pipewire.nodes.values.filter(n => n.isStream && n.isSink && n.audio
        && !/speech-dispatcher|glory-wave/i.test((n.name ?? "") + (n.properties?.["application.name"] ?? "")))
    PwObjectTracker { objects: root.sinks.concat(root.apps) }

    function label(n) { return n?.description || n?.nickname || n?.name || "?" }
    function appName(n) { const p = n.properties ?? {}; return p["application.name"] || p["media.name"] || n.name || "app" }
    function appIcon(n) {
        const p = n.properties ?? {}
        const id = p["application.icon-name"] || p["application.process.binary"] || appName(n)
        return Quickshell.iconPath(DesktopEntries.heuristicLookup(id)?.icon ?? id.toLowerCase(), "audio-x-generic")
    }

    // output device
    MouseArea {
        width: parent.width; height: Theme.px(34)
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: root.pickOpen = !root.pickOpen
        Rectangle { anchors.fill: parent; radius: root.glass ? Theme.px(17) : Theme.px(10); color: root.glass ? "transparent" : Qt.rgba(1, 1, 1, parent.containsMouse ? 0.09 : 0.05)
            border.width: root.glass ? 1 : 0; border.color: Qt.rgba(1, 1, 1, parent.containsMouse ? 0.16 : 0.10)
            FrostFill { visible: root.glass; radius: parent.radius; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.tick; tintAlpha: parent.parent.containsMouse ? 0.5 : 0.58 } }
        Row {
            anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
            spacing: Theme.px(10)
            Glyph { text: "\uf028"; size: Theme.px(12); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
            Text { text: root.label(Eq.enabled && Eq.physNode ? Eq.physNode : Pipewire.defaultAudioSink); color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                width: root.width - Theme.px(112); elide: Text.ElideRight
                font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium } }
        }
        // the equalizer: lit while it is engaged; click opens the tuner
        MouseArea {
            anchors { right: parent.right; rightMargin: Theme.px(36); verticalCenter: parent.verticalCenter }
            width: eqT.implicitWidth + Theme.px(16); height: Theme.px(20)
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: Desk.pillState = "tuner"
            Rectangle { anchors.fill: parent; radius: height / 2; color: Eq.enabled ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, parent.containsMouse ? 0.14 : 0.07) }
            Text { id: eqT; anchors.centerIn: parent; text: "EQ"; color: Eq.enabled ? Theme.primary : Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1) } }
        }
        Glyph { anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
            text: root.pickOpen ? "\uf077" : "\uf078"; size: Theme.px(10); color: Theme.pillDim }
    }
    Column {
        visible: root.pickOpen
        width: parent.width
        spacing: Theme.px(2)
        Repeater {
            model: root.sinks
            delegate: MouseArea {
                id: sk
                required property var modelData
                readonly property bool cur: Eq.enabled ? Eq.targetName === modelData.name : Pipewire.defaultAudioSink === modelData
                width: root.width; height: Theme.px(30)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { Audio.setSink(modelData); root.pickOpen = false }
                Rectangle { anchors.fill: parent; radius: Theme.px(8); color: sk.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent" }
                Row {
                    anchors { left: parent.left; leftMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(10)
                    Glyph { text: sk.cur ? "\uf00c" : ""; size: Theme.px(10); width: Theme.px(12); color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: root.label(sk.modelData); color: sk.cur ? Theme.pillText : Theme.pillDim
                        width: root.width - Theme.px(60); elide: Text.ElideRight
                        font { family: Theme.fontMono; pixelSize: Theme.px(11) }
                        anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }

    // per-app volume
    Repeater {
        model: root.apps
        delegate: Item {
          id: apw
          required property var modelData
          width: root.width; height: root.glass ? Theme.px(34) : Theme.px(24)
          Rectangle { visible: root.glass; anchors.fill: parent; radius: Theme.px(17); color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
              FrostFill { radius: parent.radius; hostScreen: root.hostScreen; hostWinY: root.hostWinY; tick: root.tick } }
          Row {
            id: ap
            readonly property var modelData: apw.modelData
            readonly property real vol: modelData.audio?.volume ?? 0
            readonly property bool muted: modelData.audio?.muted ?? false
            spacing: Theme.px(10)
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: root.glass ? Theme.px(12) : 0; rightMargin: root.glass ? Theme.px(14) : 0 }
            MouseArea {
                width: Theme.px(20); height: width
                anchors.verticalCenter: parent.verticalCenter
                cursorShape: Qt.PointingHandCursor
                onClicked: if (ap.modelData.audio) ap.modelData.audio.muted = !ap.muted
                IconImage { anchors.fill: parent; source: root.appIcon(ap.modelData); opacity: ap.muted ? 0.35 : 1 }
            }
            Text {
                width: Theme.px(90); elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
                text: root.appName(ap.modelData); color: ap.muted ? Theme.pillDim : Theme.pillText
                font { family: Theme.fontMono; pixelSize: Theme.px(10) }
            }
            Item {
                width: parent.width - Theme.px(20) - Theme.px(90) - Theme.px(40) - parent.spacing * 3; height: Theme.px(18)
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                    height: Theme.px(4); radius: 2; color: Qt.rgba(1, 1, 1, 0.12)
                    Rectangle { height: parent.height; radius: 2; width: parent.width * Math.min(1, ap.vol); color: ap.muted ? Theme.pillDim : Theme.primary } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    function set(x) { if (ap.modelData.audio) { ap.modelData.audio.muted = false; ap.modelData.audio.volume = Math.max(0, Math.min(1, x / width)) } }
                    onPressed: m => set(m.x)
                    onPositionChanged: m => { if (pressed) set(m.x) }
                    onWheel: w => { if (ap.modelData.audio) ap.modelData.audio.volume = Math.max(0, Math.min(1, ap.vol + (w.angleDelta.y > 0 ? 0.04 : -0.04))) } }
            }
            Text {
                width: Theme.px(40); horizontalAlignment: Text.AlignRight
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(ap.vol * 100) + "%"; color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(10); features: { "tnum": 1 } }
            }
          }
        }
    }
}
