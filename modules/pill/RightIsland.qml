import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

// Right pill island: volume, brightness, phone, TV, updates, network, stats, tray, weather, streak, bell, notes.
Row {
    id: root
    property string screenName: ""
    signal statsHover(bool on, Item anchor)
    signal weatherHover(bool on, Item anchor)
    signal trayMenu(var item, Item anchor)
    spacing: Theme.px(16)

    // ---- volume ----
    MouseArea {
        visible: Config.s.showVolume
        width: vol.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.RightButton) { Desk.pillScreen = root.screenName; Desk.pillState = Desk.pillState === "tuner" ? "" : "tuner" }
            else Audio.toggleMute()
        }
        onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.03 : -0.03)
        BarMod { id: vol; glyph: Audio.glyph; label: Audio.muted ? "muted" : Math.round(Audio.volume * 100) + "%"
            tint: Audio.muted ? Theme.error : Theme.pillText }
    }

    // ---- brightness (ddcutil) ----
    MouseArea {
        visible: Config.s.showBrightness && Brightness.available
        width: bri.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = "control" }
        onWheel: w => Brightness.step(w.angleDelta.y > 0 ? 0.05 : -0.05)
        BarMod { id: bri; glyph: "\uf185"; label: Brightness.pct + "%"; tint: Theme.primary }
    }

    // ---- phone (KDE Connect) ----
    MouseArea {
        visible: Config.s.showPhone && Phone.hasDevice
        width: phn.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton) Phone.sendClip(); else Phone.ping() }
        BarMod {
            id: phn
            glyph: Phone.charging ? "\uf0e7" : "\uf10b"
            label: Phone.reachable ? (Phone.battery >= 0 ? Phone.battery + "%" : Phone.name) : "off"
            tint: Phone.reachable ? Theme.primary : Theme.pillDim
            textTint: Phone.reachable ? Theme.pillText : Theme.pillDim
        }
    }

    // ---- TV remote (ADB) ----
    MouseArea {
        visible: Config.s.showTv
        width: tvMod.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = Desk.pillState === "tv" ? "" : "tv" }
        BarMod {
            id: tvMod
            glyph: "\uf26c"
            label: TvRemote.reachable && TvRemote.awake ? "TV" : ""
            tint: TvRemote.reachable && TvRemote.awake ? Theme.primary : Theme.pillDim
            textTint: Theme.pillText
        }
    }

    // ---- updates & failed systemd units ----
    MouseArea {
        visible: Config.s.showUpdates && SysHealth.hasAlert
        width: updMod.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton) SysHealth.refresh(); else if (SysHealth.failedUnits > 0 && SysHealth.totalUpdates === 0) SysHealth.inspectFailed(); else SysHealth.upgrade() }
        BarMod {
            id: updMod
            glyph: SysHealth.failedUnits > 0 ? "\uf071" : "\uf019"
            label: SysHealth.failedUnits > 0 ? (SysHealth.failedUnits + "!") : String(SysHealth.totalUpdates)
            tint: SysHealth.failedUnits > 0 ? Theme.error : Theme.primary
            textTint: SysHealth.failedUnits > 0 ? Theme.error : Theme.pillText
        }
    }

    // ---- network ----
    MouseArea {
        visible: Config.s.showNetwork
        width: netMod.implicitWidth + (vpnBadge.shown ? vpnBadge.width + Theme.px(6) : 0); height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = Desk.pillState === "net" ? "" : "net" }
        BarMod {
            id: netMod
            glyph: Net.glyph; tint: Theme.primary
            label: Stats.down > 150 * 1024 ? "↓ " + Stats.fmtRate(Stats.down) : Net.label
        }
        // VPN badge (idea: ActivSpot): the lock snaps shut when a VPN comes up. Only while one is connected.
        Item {
            id: vpnBadge
            readonly property bool shown: Config.s.showVpn && Net.vpn !== ""
            visible: shown
            anchors { left: netMod.right; leftMargin: Theme.px(6); verticalCenter: parent.verticalCenter }
            width: Theme.px(14); height: Theme.px(14)
            property bool locked: false
            onShownChanged: if (shown) { locked = false; snap.restart() } else locked = false
            Glyph { id: vpnLock; anchors.centerIn: parent; text: vpnBadge.locked ? "\uf023" : "\uf09c"; size: Theme.px(12); color: vpnBadge.locked ? Theme.primary : Theme.pillDim }
            SequentialAnimation {
                id: snap
                PauseAnimation { duration: 260 }
                ScriptAction { script: vpnBadge.locked = true }
                NumberAnimation { target: vpnLock; property: "scale"; from: 1.7; to: 1; duration: 220; easing.type: Easing.OutBack }
            }
        }
    }

    // ---- system: cpu · gpu ----
    MouseArea {
        id: statsArea
        visible: Config.s.showStats
        width: statsRow.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        onContainsMouseChanged: root.statsHover(containsMouse, statsArea)
        function heat(t) { return t >= 85 ? Theme.error : t >= 72 ? Theme.warn : Theme.pillText }
        Row {
            id: statsRow
            spacing: Theme.px(12)
            anchors.verticalCenter: parent.verticalCenter
            BarMod { glyph: "\uf2db"; label: Math.round(Stats.cpu * 100) + "%"; textTint: statsArea.heat(Stats.cpuTemp) }
            BarMod { glyph: "\uf26c"; label: Math.round(Stats.gpu * 100) + "%"; textTint: statsArea.heat(Stats.gpuTemp) }
        }
    }

    // ---- tray ----
    Row {
        visible: Config.s.showTray && SystemTray.items.values.length > 0
        spacing: Theme.px(8)
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: SystemTray.items
            delegate: MouseArea {
                id: ti
                required property var modelData
                width: Theme.px(16); height: Theme.px(16)
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    if (m.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate()
                    else if (modelData.hasMenu) root.trayMenu(modelData, ti)
                }
                IconImage { anchors.fill: parent; source: ti.modelData.icon }
            }
        }
    }

    // ---- weather ----
    MouseArea {
        id: wxArea
        visible: Config.s.showWeather && Stats.hasWeather
        width: wxMod.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onContainsMouseChanged: root.weatherHover(containsMouse, wxArea)
        onClicked: m => {
            root.weatherHover(false, wxArea)
            Desk.pillScreen = root.screenName
            if (m.button === Qt.RightButton) { Desk.settingsTab = 8; Desk.pillState = "settings" }
            else Desk.pillState = Desk.pillState === "control" ? "" : "control"
        }
        BarMod {
            id: wxMod
            glyph: Stats.weatherIcon
            tint: Theme.primary
            label: Math.round(Stats.tempF) + "°"
        }
    }

    // ---- GitHub streak ----
    MouseArea {
        id: streak
        visible: Config.s.showStreak && Poke.trainer.login !== ""
        readonly property int days: Poke.trainer.streak ?? 0
        readonly property int today: Poke.trainer.today ?? 0
        readonly property bool hot: days > 0 || today > 0
        width: streakRow.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        Row {
            id: streakRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(5)
            Glyph {
                id: flame
                text: "\uf06d"; size: Theme.px(12)
                color: streak.hot ? "#ff8a3d" : Theme.pillDim
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on scale {
                    running: streak.hot && streak.visible && Motion.scale > 0; loops: Animation.Infinite
                    NumberAnimation { to: 1.18; duration: 420; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.94; duration: 380; easing.type: Easing.InOutSine }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: streak.containsMouse ? (streak.days + "d streak · " + streak.today + " today") : String(streak.days)
                color: streak.hot ? Theme.pillText : Theme.pillDim
                font { family: Theme.fontMono; pixelSize: Theme.px(12) }
            }
        }
    }

    // ---- notification centre button ----
    MouseArea {
        id: bellBtn
        visible: Config.s.showBell
        width: Theme.px(28); height: Theme.px(26)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor; hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.RightButton) { Desk.setDnd(!Desk.dnd); return }
            Desk.pillScreen = root.screenName; Desk.pillState = Desk.pillState === "notifs" ? "" : "notifs"
        }
        Rectangle { anchors.fill: parent; radius: height / 2
            color: Desk.pillState === "notifs" && Desk.pillScreen === root.screenName ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
                 : Theme.wash(bellBtn.containsMouse ? 0.1 : 0.04)
            Behavior on color { ColorAnimation { duration: 120 } } }
        Glyph { id: bellG; anchors.centerIn: parent; text: Desk.dnd ? "\uf1f6" : "\uf0f3"; size: Theme.px(12)
            color: Desk.dnd ? Theme.pillDim : (Notifs.unread > 0 ? Theme.primary : Theme.pillText)
            transformOrigin: Item.Top
            SequentialAnimation { id: bellRing
                NumberAnimation { target: bellG; property: "rotation"; to: 16; duration: 80 }
                NumberAnimation { target: bellG; property: "rotation"; to: -14; duration: 140 }
                NumberAnimation { target: bellG; property: "rotation"; to: 8; duration: 110 }
                NumberAnimation { target: bellG; property: "rotation"; to: 0; duration: 90 } }
            Connections { target: Notifs; function onSerialChanged() { if (!Desk.dnd && Motion.scale > 0) bellRing.restart() } } }
        Rectangle {
            visible: Notifs.unread > 0
            anchors { right: parent.right; top: parent.top; rightMargin: -Theme.px(3); topMargin: -Theme.px(3) }
            width: Math.max(Theme.px(15), bellTxt.implicitWidth + Theme.px(7)); height: Theme.px(15); radius: height / 2
            color: Theme.primary
            Text { id: bellTxt; anchors.centerIn: parent; text: Notifs.unread > 99 ? "99+" : Notifs.unread; color: Theme.inkOnPrimary
                font { family: Theme.fontMono; pixelSize: Theme.px(9); weight: Font.Bold } }
        }
        Rectangle { visible: Desk.dnd; anchors.centerIn: parent; width: Theme.px(16); height: Theme.px(1.5); rotation: -45; color: Theme.pillDim; opacity: 0.8 }
    }

    // ---- notes count ----
    MouseArea {
        visible: Config.s.showNotes && Notes.open > 0
        width: notesRow.implicitWidth; height: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        cursorShape: Qt.PointingHandCursor
        onClicked: { Desk.pillScreen = root.screenName; Desk.pillState = "notes" }
        Row { id: notesRow; spacing: Theme.px(5); anchors.verticalCenter: parent.verticalCenter
            Glyph { text: "\uf249"; size: Theme.px(11); color: "#ffd166"; anchors.verticalCenter: parent.verticalCenter }
            Text { text: Notes.open; color: Theme.pillText; anchors.verticalCenter: parent.verticalCenter
                font { family: Theme.fontMono; pixelSize: Theme.px(12) } } }
    }
}
