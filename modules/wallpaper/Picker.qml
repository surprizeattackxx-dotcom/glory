import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Wallpaper picker: the choices as tilted cards in a row, the selected one in front.
// Left/Right or wheel to browse, Enter or click to apply. The shell recolours itself to the choice.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "glory-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    component Chip: MouseArea {
        id: chip
        property string label: ""
        property bool on: false
        implicitWidth: cl.implicitWidth + Theme.px(26); implicitHeight: Theme.px(34)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Rectangle { anchors.fill: parent; radius: height / 2
            color: chip.on ? Theme.pillText : Qt.rgba(1, 1, 1, chip.containsMouse ? 0.14 : 0.07)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
            Behavior on color { ColorAnimation { duration: 120 } } }
        Text { id: cl; anchors.centerIn: parent; text: chip.label; color: chip.on ? Theme.pitch : Theme.pillText
            font { family: Theme.fontMono; pixelSize: Theme.px(12); weight: chip.on ? Font.Bold : Font.Normal } }
    }

    function close() { Desk.pickerOpen = false }
    property string tab: Desk.pickerTab          // library | wallhaven
    Component.onCompleted: if (tab === "wallhaven") Qt.callLater(() => { search.forceActiveFocus(); if (!Wallhaven.items.length) Wallhaven.search(true) })
    // colour filter (dominant colour from scripts/wallcolors.py); "" = everything
    property string colorF: ""
    readonly property var items: colorF === "" ? Wall.choices
        : Wall.choices.filter(c => c.kind === "image" && WallMore.bucketOf(c.path) === colorF)
    onColorFChanged: { sel = 0; pos = 0 }
    // what the chosen target shows now (highlighted when the picker opens)
    readonly property var shown: Wall.target === "all" || Wall.target.startsWith("span") ? Wall.current
                               : Wall.descFor(Wall.target)
    property int sel: Math.max(0, items.findIndex(c => c.kind === shown.kind && c.path === shown.path))
    property real pos: sel
    Behavior on pos { SpringAnimation { spring: 4.2; damping: 0.4; epsilon: 0.001 } }

    function go(d) { sel = Math.max(0, Math.min(items.length - 1, sel + d)) }
    // type a letter to jump to the next wallpaper whose name starts with it
    function jumpTo(ch) {
        const n = items.length
        for (let k = 1; k <= n; k++) { const i = (sel + k) % n; if ((items[i].name ?? "").toLowerCase().startsWith(ch)) { sel = i; return } }
    }
    function pick() { if (items[sel]) { Wall.apply(items[sel], Wall.target); close() } }
    // Pre-cut the highlighted wallpaper once browsing settles on it.
    onSelChanged: precut.restart()
    Timer {
        id: precut; interval: 600; running: true
        onTriggered: { const c = win.items[win.sel]; if (c && c.kind === "image") Wall.prepare(c.path) }
    }

    Rectangle {
        id: keysBg
        anchors.fill: parent
        color: Qt.rgba(0.02, 0.03, 0.07, 0.74)
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: win.close(); onWheel: w => win.go(w.angleDelta.y > 0 ? -1 : 1) }
        focus: true
        Keys.onEscapePressed: win.close()
        Keys.onLeftPressed: win.go(-1)
        Keys.onRightPressed: win.go(1)
        Keys.onTabPressed: win.tab = win.tab === "library" ? "wallhaven" : "library"
        Keys.onPressed: e => {
            if (e.key === Qt.Key_PageDown) { win.go(10); e.accepted = true }
            else if (e.key === Qt.Key_PageUp) { win.go(-10); e.accepted = true }
            else if (e.key === Qt.Key_Home) { win.go(-9999); e.accepted = true }
            else if (e.key === Qt.Key_End) { win.go(9999); e.accepted = true }
            else if (e.text.length === 1 && /[a-z0-9]/i.test(e.text)) { win.jumpTo(e.text.toLowerCase()); e.accepted = true }
        }
        Keys.onReturnPressed: win.pick()
        Keys.onEnterPressed: win.pick()
    }

    // ---- top: tabs + which screen(s) the pick goes to ----
    Column {
        id: topBar
        z: 200
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Theme.px(110) }
        spacing: Theme.px(14)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.px(8)
            Chip { label: "Library"; on: win.tab === "library"; onClicked: win.tab = "library" }
            Chip { label: "Wallhaven"; on: win.tab === "wallhaven"; onClicked: { win.tab = "wallhaven"; if (!Wallhaven.items.length) Wallhaven.search(true) } }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.px(6)
            Text { text: "set on"; color: Theme.textFaint; anchors.verticalCenter: parent.verticalCenter; rightPadding: Theme.px(6)
                font { family: Theme.fontMono; pixelSize: Theme.px(11); letterSpacing: Theme.px(1) } }
            Repeater {
                model: Wall.targets
                delegate: Chip { required property var modelData; label: modelData.id === "ws" ? "Workspace " + Wall.focusedWs : modelData.name; on: Wall.target === modelData.id; onClicked: Wall.target = modelData.id }
            }
            // this workspace has its own wallpaper: offer to go back to the monitor's normal one
            Chip { visible: Wall.target === "ws" && Wall.wsHas(Wall.focusedWs); label: "forget"; onClicked: Wall.forgetWs() }
        }
    }

    Item {
        id: stage
        visible: win.tab === "library"
        anchors.fill: parent
        readonly property real cw: Theme.px(560)
        readonly property real ch: Theme.px(330)

        Repeater {
            model: win.items
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property real d: index - win.pos
                readonly property real ad: Math.abs(d)
                visible: ad < 3.6
                width: stage.cw; height: stage.ch
                x: stage.width / 2 - width / 2 + d * stage.cw * 0.62 + Math.sign(d) * Math.min(1, ad) * stage.cw * 0.28
                y: stage.height / 2 - height / 2 - Theme.px(30)
                z: 100 - ad * 10
                scale: 1 - Math.min(ad, 3) * 0.13
                opacity: 1 - Math.max(0, ad - 2.2) * 0.7
                transform: Rotation {
                    origin.x: card.width / 2; origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: -Math.max(-1, Math.min(1, card.d)) * 44
                }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.px(22)
                    color: Theme.card
                    border.width: card.ad < 0.5 ? 2 : 1
                    border.color: card.ad < 0.5 ? Theme.primary : Theme.hairline
                    Image {
                        anchors.fill: parent
                        visible: card.modelData.kind === "image"
                        source: card.modelData.kind === "image" && card.ad < 3.2 ? "file://" + card.modelData.path : ""
                        sourceSize: Qt.size(stage.cw * 1.2, stage.ch * 1.2)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // the live scene card: a painted sketch of the scene in the current mood
                    Rectangle {
                        anchors.fill: parent; visible: card.modelData.kind === "scene"
                        gradient: Gradient {
                            GradientStop { position: 0; color: Scene.colA }
                            GradientStop { position: 0.6; color: Qt.darker(Scene.colB, 2.2) }
                            GradientStop { position: 1; color: Qt.darker(Scene.colC, 2.6) }
                        }
                        Rectangle { x: parent.width * 0.66; y: parent.height * 0.18; width: parent.height * 0.5; height: width; radius: width / 2
                            gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(Scene.colD, 1.2) } GradientStop { position: 1; color: Qt.darker(Scene.colB, 1.6) } } }
                        Text { anchors { left: parent.left; bottom: parent.bottom; margins: Theme.px(18) } text: "LIVE"; color: Theme.primary; font { family: Theme.fontMono; pixelSize: Theme.px(12); letterSpacing: Theme.px(4) } }
                    }
                    MouseArea { anchors.fill: parent; onClicked: card.ad < 0.5 ? win.pick() : (win.sel = card.index) }
                }
                // reflection-ish ground shadow
                Rectangle { anchors { top: parent.bottom; topMargin: Theme.px(6); horizontalCenter: parent.horizontalCenter } width: parent.width * 0.8; height: Theme.px(18); radius: height / 2; color: Qt.rgba(0, 0, 0, 0.35); opacity: card.ad < 0.5 ? 1 : 0.4 }
            }
        }

        // colour filter swatches
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Theme.px(230) }
            spacing: Theme.px(10)
            Chip { label: "all"; on: win.colorF === ""; onClicked: win.colorF = "" }
            Repeater {
                model: WallMore.buckets
                delegate: MouseArea {
                    id: sw
                    required property string modelData
                    readonly property int n: Object.values(WallMore.colors).filter(c => c.bucket === sw.modelData).length
                    visible: n > 0
                    width: Theme.px(34); height: width
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: win.colorF = win.colorF === modelData ? "" : modelData
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * (win.colorF === sw.modelData ? 1 : sw.containsMouse ? 0.9 : 0.78); height: width; radius: width / 2
                        color: WallMore.swatch[sw.modelData]
                        border.width: win.colorF === sw.modelData ? 3 : 1
                        border.color: win.colorF === sw.modelData ? Theme.pillText : Qt.rgba(1, 1, 1, 0.18)
                        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: win.items.length === 0
            text: "nothing in that colour yet"
            color: Theme.textFaint; font { family: Theme.fontMono; pixelSize: Theme.px(14) }
        }

        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(120) }
            spacing: Theme.px(8)
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.items[win.sel]?.name ?? ""; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.px(26); weight: Font.DemiBold } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "left / right browse    page up / down jump 10    type a letter to jump    tab wallhaven    enter apply    esc close"; color: Theme.textFaint; font { family: Theme.fontMono; pixelSize: Theme.px(12); letterSpacing: Theme.px(2) } }
        }
    }

    // ---- Wallhaven ----
    Connections {
        target: Wallhaven
        // a downloaded wallpaper goes straight on, to the chosen target
        function onDownloaded(id, path) { if (win.wantId === id) { win.wantId = ""; Wall.applyPath(path, Wall.target); win.close() } }
    }
    property string wantId: ""
    onTabChanged: if (tab === "wallhaven") { search.forceActiveFocus(); if (!Wallhaven.items.length) Wallhaven.search(true) } else keysBg.forceActiveFocus()

    Item {
        id: wh
        visible: win.tab === "wallhaven"
        anchors { fill: parent; topMargin: topBar.y + topBar.height + Theme.px(24); leftMargin: Theme.px(160); rightMargin: Theme.px(160); bottomMargin: Theme.px(80) }

        Row {
            id: whBar
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.px(8)
            Rectangle {
                width: Theme.px(420); height: Theme.px(38); radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.07); border.width: 1; border.color: search.activeFocus ? Theme.primary : Qt.rgba(1, 1, 1, 0.1)
                TextInput {
                    id: search
                    anchors { fill: parent; leftMargin: Theme.px(18); rightMargin: Theme.px(18) }
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.pillText; selectionColor: Theme.primary; clip: true
                    font { family: Theme.fontMono; pixelSize: Theme.px(13) }
                    text: Wallhaven.query
                    onAccepted: { Wallhaven.query = text.trim(); Wallhaven.search(true) }
                    Keys.onEscapePressed: win.close()
                    Keys.onTabPressed: win.tab = "library"
                    Text { visible: !search.text; anchors.verticalCenter: parent.verticalCenter
                        text: "search wallhaven, enter"; color: Theme.textFaint; font: search.font }
                }
            }
            Repeater {
                model: [{ v: "toplist", t: "Top" }, { v: "hot", t: "Hot" }, { v: "date_added", t: "New" }, { v: "random", t: "Random" }]
                delegate: Chip { required property var modelData; label: modelData.t; on: Wallhaven.sorting === modelData.v
                    onClicked: { Wallhaven.sorting = modelData.v; Wallhaven.search(true) } }
            }
            Chip { label: "Anime"; on: Wallhaven.category === "010"; onClicked: { Wallhaven.category = Wallhaven.category === "010" ? "110" : "010"; Wallhaven.search(true) } }
            Chip { label: "4K+"; on: Wallhaven.uhd; onClicked: { Wallhaven.uhd = !Wallhaven.uhd; Wallhaven.search(true) } }
            Chip { label: "Ultrawide"; on: Wallhaven.wide; onClicked: { Wallhaven.wide = !Wallhaven.wide; Wallhaven.search(true) } }
        }

        GridView {
            id: grid
            anchors { left: parent.left; right: parent.right; top: whBar.bottom; bottom: parent.bottom; topMargin: Theme.px(22) }
            clip: true
            readonly property int cols: Math.max(2, Math.floor(width / Theme.px(380)))
            cellWidth: width / cols
            cellHeight: cellWidth * 9 / 16 + Theme.px(12)
            model: Wallhaven.items
            boundsBehavior: Flickable.StopAtBounds
            onAtYEndChanged: if (atYEnd && Wallhaven.items.length) Wallhaven.more()
            delegate: MouseArea {
                id: th
                required property var modelData
                readonly property bool busy: !!Wallhaven.downloading[modelData.id]
                width: grid.cellWidth; height: grid.cellHeight
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { win.wantId = modelData.id; Wallhaven.download(modelData) }
                ClippingRectangle {
                    anchors { fill: parent; margins: Theme.px(6); bottomMargin: Theme.px(10) }
                    radius: Theme.px(16)
                    color: th.modelData.colors[0] ?? Theme.card
                    border.width: th.containsMouse ? 2 : 0; border.color: Theme.primary
                    scale: th.containsMouse ? 1.025 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Image { anchors.fill: parent; source: th.modelData.thumb; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: Theme.px(30)
                        gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.7) } }
                        Row {
                            anchors { left: parent.left; leftMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                            spacing: Theme.px(4)
                            Repeater { model: th.modelData.colors.slice(0, 5)
                                delegate: Rectangle { required property var modelData; width: Theme.px(10); height: width; radius: width / 2; color: modelData; anchors.verticalCenter: parent.verticalCenter } }
                        }
                        Text { anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                            text: th.modelData.res; color: "white"; font { family: Theme.fontMono; pixelSize: Theme.px(10) } }
                    }
                    Rectangle {
                        anchors.fill: parent; visible: th.busy; color: Qt.rgba(0, 0, 0, 0.55)
                        Text { anchors.centerIn: parent; text: "downloading…"; color: "white"; font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold } }
                    }
                }
            }
        }
        Text {
            anchors.centerIn: grid
            visible: Wallhaven.error !== "" || (Wallhaven.loading && !Wallhaven.items.length)
            text: Wallhaven.error || "loading…"
            color: Theme.textFaint; font { family: Theme.fontMono; pixelSize: Theme.px(14) }
        }
    }
}
