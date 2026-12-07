import QtQuick
import Quickshell
import qs.core
import qs.services
import qs.components

// Draggable desktop widgets rendered on non-hero work monitors' background layer.
// Positions are stored per-monitor as normalized 0..1 coordinates in Config.s.dwPos.
Item {
    id: root
    required property string screenName
    property bool frozen: false
    anchors.fill: parent

    function getPos(id, defX, defY) {
        const key = screenName + ":" + id
        const p = (Config.s.dwPos && Config.s.dwPos[key]) ? Config.s.dwPos[key] : null
        return p ? { x: p.x, y: p.y } : { x: defX, y: defY }
    }
    function savePos(id, px, py) {
        const nx = Math.max(0.01, Math.min(0.99, px / Math.max(1, root.width)))
        const ny = Math.max(0.01, Math.min(0.99, py / Math.max(1, root.height)))
        const next = Object.assign({}, Config.s.dwPos || {})
        next[screenName + ":" + id] = { x: nx, y: ny }
        Config.s.dwPos = next
    }
    function hideWidget(id) {
        if (id === "clock") Config.s.dwClock = false
        else if (id === "weather") Config.s.dwWeather = false
        else if (id === "media") Config.s.dwMedia = false
        else if (id === "stats") Config.s.dwStats = false
        else if (id === "viz") Config.s.dwViz = false
        else if (id === "pet") Config.s.dwPet = false
    }

    component DwCard: Rectangle {
        id: card
        required property string wid
        required property real defX
        required property real defY
        default property alias body: inner.data

        readonly property var saved: root.getPos(wid, defX, defY)
        function syncPos() {
            x = Math.max(Theme.px(16), Math.min(Math.max(Theme.px(16), root.width - width - Theme.px(16)), saved.x * root.width))
            y = Math.max(Theme.px(16), Math.min(Math.max(Theme.px(16), root.height - height - Theme.px(64)), saved.y * root.height))
        }
        onSavedChanged: if (!dragArea.drag.active) syncPos()
        onWidthChanged: if (!dragArea.drag.active) syncPos()
        onHeightChanged: if (!dragArea.drag.active) syncPos()
        Component.onCompleted: syncPos()
        Connections {
            target: root
            function onWidthChanged() { if (!dragArea.drag.active) card.syncPos() }
            function onHeightChanged() { if (!dragArea.drag.active) card.syncPos() }
        }

        radius: Theme.panelRadius
        color: Theme.pitch
        border.width: Theme.pillEdgeW
        border.color: dragArea.containsMouse || dragArea.drag.active ? Theme.primary : Theme.pillEdge
        clip: true
        Behavior on border.color { ColorAnimation { duration: 150 } }

        HoloHud { brackets: true; bracketLen: Theme.px(8); intensity: dragArea.containsMouse ? 0.85 : 0.45 }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            drag.target: card
            drag.minimumX: Theme.px(16)
            drag.maximumX: Math.max(Theme.px(16), root.width - card.width - Theme.px(16))
            drag.minimumY: Theme.px(16)
            drag.maximumY: Math.max(Theme.px(16), root.height - card.height - Theme.px(64))
            onReleased: root.savePos(card.wid, card.x, card.y)
        }

        // Hover header: drag grip + close button
        Row {
            anchors { top: parent.top; right: parent.right; margins: Theme.px(8) }
            spacing: Theme.px(6)
            opacity: dragArea.containsMouse || closeBtn.containsMouse ? 0.9 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            z: 2
            Text {
                text: "⋮⋮"
                color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(10) }
                anchors.verticalCenter: parent.verticalCenter
            }
            MouseArea {
                id: closeBtn
                width: Theme.px(16); height: Theme.px(16)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.hideWidget(card.wid)
                Text {
                    anchors.centerIn: parent
                    text: "×"
                    color: closeBtn.containsMouse ? Theme.primary : Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold }
                }
            }
        }

        Item {
            id: inner
            anchors { fill: parent; margins: Theme.px(16) }
        }
    }

    SystemClock { id: clk; precision: root.frozen ? SystemClock.Minutes : SystemClock.Seconds }

    // 1. Clock widget
    DwCard {
        wid: "clock"; defX: 0.03; defY: 0.05
        visible: Config.s.dwClock
        width: Theme.px(230); height: Theme.px(106)
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(2)
            Row {
                spacing: Theme.px(4)
                Text {
                    text: Qt.formatTime(clk.date, Config.s.clock24 ? "HH:mm" : "h:mm")
                    color: Theme.pillText
                    font { family: Theme.fontDisplay; pixelSize: Theme.px(42); weight: Font.Light }
                }
                Text {
                    visible: !Config.s.clock24
                    text: Qt.formatTime(clk.date, "AP").toLowerCase()
                    color: Theme.primary
                    anchors.baseline: parent.children[0].baseline
                    font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold }
                }
            }
            Text {
                text: Qt.formatDate(clk.date, "ddd · MMM d").toUpperCase()
                color: Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(11); letterSpacing: Theme.px(1.5) }
            }
        }
    }

    // 2. Weather widget
    DwCard {
        wid: "weather"; defX: 0.03; defY: 0.19
        visible: Config.s.dwWeather && Stats.hasWeather
        width: Theme.px(230); height: Theme.px(92)
        Row {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Theme.px(14)
            Text {
                id: weatherGlyph
                anchors.verticalCenter: parent.verticalCenter
                text: Stats.weatherIcon
                color: Theme.primary
                font { family: Theme.fontMono; pixelSize: Theme.px(32) }
            }
            Column {
                width: parent.width - weatherGlyph.implicitWidth - parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(2)
                Text {
                    text: Math.round(Stats.tempF) + Stats.unit
                    color: Theme.pillText
                    font { family: Theme.fontDisplay; pixelSize: Theme.px(28); weight: Font.Light }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: (Stats.place ? Stats.place + " · " : "") + Math.round(Stats.hiF) + "° / " + Math.round(Stats.loF) + "°"
                    color: Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(10.5) }
                }
            }
        }
    }

    // 3. System stats widget
    DwCard {
        wid: "stats"; defX: 0.03; defY: 0.31
        visible: Config.s.dwStats
        width: Theme.px(230); height: Theme.px(118)
        Column {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Theme.px(9)
            Repeater {
                model: [
                    { k: "CPU", v: Stats.cpu, c: Theme.primary },
                    { k: "GPU", v: Stats.gpu, c: Theme.secondary },
                    { k: "RAM", v: Stats.ram, c: Theme.tertiary }
                ]
                delegate: Column {
                    required property var modelData
                    width: parent.width
                    spacing: Theme.px(3)
                    Item {
                        width: parent.width; height: Theme.px(13)
                        Text { anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: modelData.k; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold } }
                        Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: Math.round(modelData.v * 100) + "%"; color: Theme.pillText; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    }
                    Rectangle {
                        width: parent.width; height: Theme.px(4); radius: height / 2
                        color: Qt.rgba(1, 1, 1, 0.08)
                        Rectangle {
                            width: Math.max(Theme.px(4), parent.width * Math.min(1, Math.max(0, modelData.v)))
                            height: parent.height; radius: height / 2
                            color: modelData.c
                            Behavior on width { NumberAnimation { duration: 240 } }
                        }
                    }
                }
            }
        }
    }

    // 4. Media widget
    DwCard {
        wid: "media"; defX: 0.78; defY: 0.05
        visible: Config.s.dwMedia && Media.active
        width: Theme.px(290); height: Theme.px(96)
        Row {
            anchors.fill: parent
            spacing: Theme.px(12)
            Rectangle {
                width: Theme.px(64); height: Theme.px(64); radius: Theme.px(8)
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.pitchCard; clip: true
                Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
            Column {
                width: parent.width - Theme.px(76)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(3)
                Text { width: parent.width; elide: Text.ElideRight; text: Media.title || "Nothing playing"; color: Theme.pillText; font { family: Theme.fontText; pixelSize: Theme.px(13); weight: Font.Medium } }
                Text { width: parent.width; elide: Text.ElideRight; text: Media.artist || ""; color: Theme.pillDim; font { family: Theme.fontText; pixelSize: Theme.px(11) } }
                Row {
                    spacing: Theme.px(14)
                    topPadding: Theme.px(2)
                    MouseArea { width: Theme.px(20); height: Theme.px(20); cursorShape: Qt.PointingHandCursor; onClicked: Media.previous()
                        Text { anchors.centerIn: parent; text: "\uf048"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(12) } } }
                    MouseArea { width: Theme.px(20); height: Theme.px(20); cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle()
                        Text { anchors.centerIn: parent; text: Media.playing ? "\uf04c" : "\uf04b"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(13) } } }
                    MouseArea { width: Theme.px(20); height: Theme.px(20); cursorShape: Qt.PointingHandCursor; onClicked: Media.next()
                        Text { anchors.centerIn: parent; text: "\uf051"; color: Theme.pillDim; font { family: Theme.fontMono; pixelSize: Theme.px(12) } } }
                }
            }
        }
    }

    // 5. Audio visualizer widget
    DwCard {
        wid: "viz"; defX: 0.78; defY: 0.19
        visible: Config.s.dwViz
        width: Theme.px(290); height: Theme.px(88)
        Row {
            anchors.centerIn: parent
            spacing: Theme.px(7)
            height: Theme.px(46)
            Repeater {
                model: Wave.bars
                delegate: Rectangle {
                    required property int index
                    readonly property real lv: (Wave.levels && index < Wave.levels.length) ? Wave.levels[index] : 0
                    width: Theme.px(11)
                    height: Math.max(Theme.px(5), parent.height * Math.min(1, lv * 1.15))
                    anchors.bottom: parent.bottom
                    radius: width / 2
                    color: index % 2 === 0 ? Theme.primary : Theme.secondary
                    opacity: 0.35 + lv * 0.65
                    Behavior on height { NumberAnimation { duration: 75 } }
                }
            }
        }
    }

    // 6. Walking pet companion widget
    DwCard {
        wid: "pet"; defX: 0.78; defY: 0.31
        visible: Config.s.dwPet
        width: Theme.px(230); height: Theme.px(104)
        Item {
            id: petArena
            anchors.fill: parent
            readonly property real padX: Theme.px(10)
            property real catX: (width - dwCat.width) / 2
            Behavior on catX { NumberAnimation { duration: 320; easing.type: Easing.Linear } }
            PillPet {
                id: dwCat
                pxSize: Math.max(4, Math.round(Theme.px(5)))
                x: petArena.catX
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: dwCat.statusText !== "" ? -Theme.px(3) : 0
                Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
            Text {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -Theme.px(6) }
                text: dwCat.statusText
                opacity: dwCat.statusText !== "" ? 0.80 : 0
                color: dwCat.isHot ? Theme.error : Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Medium }
                Behavior on opacity { NumberAnimation { duration: 180 } }
            }
            Timer {
                interval: 340
                running: Config.s.dwPet && !root.frozen && dwCat.catState === "walk"
                repeat: true
                onTriggered: {
                    const minX = petArena.padX
                    const maxX = Math.max(minX, petArena.width - dwCat.width - petArena.padX)
                    const next = petArena.catX + dwCat.walkDir * Theme.px(10)
                    if (next <= minX) { dwCat.walkDir = 1; petArena.catX = minX }
                    else if (next >= maxX) { dwCat.walkDir = -1; petArena.catX = maxX }
                    else petArena.catX = next
                }
            }
        }
    }
}
